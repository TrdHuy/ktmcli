"""Read the frozen synthetic vectors. Never run the manual Windows oracle or refresh its output."""
from base64 import b64decode
from hashlib import sha256
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile

from inputs import read


def frozen(*, local_replay=False):
    # No external paths or user profiles. Restrict this test to the ten rows from the pinned commit.
    source = read("Client", "Assets/Scripts/FSPlay/KiemVu/Utilities/KTCrypto.cs").decode("utf-8-sig")
    tests = read("Client", "tests/ClientBaseline/WindowsCryptoTests.cs").decode("utf-8-sig")
    # Read the declared inputs for provenance only. The original producer must run manually on Windows.
    original = read("Client", "tests/ClientOracle/Program.cs").decode("utf-8-sig")
    literals = re.search(r"foreach\(var text in new\[\]\{(.+), new string\('x',1024\)", original)[1]
    declared = [s.encode() for s in json.loads("[" + literals + "]")] + [b"x" * 1024]
    assert len(declared) == 4
    rows = read("Client", "tests/ClientBaseline/windows-crypto.txt").decode("utf-8-sig").splitlines()
    assert len(rows) == 10
    chars = {int(i): c for i, c in re.findall(r"\{\s*\(byte\)\s*(\d+),\s*'(.)'\s*\}", source)}
    assert set(chars) == set(range(65))
    settings = dict(re.findall(r'private static string _(hash|salt|vector)\s*=\s*"([^"]+)"', source))
    assert settings.pop("hash").upper() == "SHA1"
    assert "int _iterations = 2;" in source and "int _keySize = 256;" in source
    mask = re.search(r'Enumerable.Repeat\("([A-Fa-f0-9]+)"\s*,\s*16', tests)[1]
    cases = []
    for i, row in enumerate(rows):
        kind, plain, cipher = row.split("\t")
        assert kind == ("credential" if i < 4 else "resource")
        data = b64decode(plain, validate=True)
        # Keep the expected text out of the browser. Compare a one-way digest only.
        if i < 4:
            if data != declared[i]:
                raise ValueError("Synthetic Windows fixture mismatch")
            cases.append([cipher, sha256(data).hexdigest()])
        else:
            assert len(data) == (136, 137, 140, 255, 256, 1024)[i - 4]
            assert all(value == j * 31 % 256 for j, value in enumerate(data))
            cases.append([cipher, plain])
    if local_replay:
        # Only pass the four synthetic inputs to the standalone Linux comparison.
        from base64 import b64encode
        settings["synthetic"] = [b64encode(item).decode("ascii") for item in declared]
    return dict(settings, table="".join(chars[i] for i in range(65)), mask=mask * 16, cases=cases)


def main():
    values = json.dumps(frozen(local_replay=True), separators=(",", ":"))
    with tempfile.TemporaryDirectory() as tmp:
        here = Path(__file__).resolve().parent
        env = dict(PATH=os.environ["PATH"], HOME=tmp)
        cmd = [os.environ.get("G", os.environ.get("GODOT", "godot")), "--headless",
               "--path", str(here.parent / "client"), "--quit-after", "5",
               "--script", str(here / "test_windows_vectors.gd")]
        result = subprocess.run(cmd, env=env, input=(values+"\n").encode(), capture_output=True, timeout=15)
        if result.returncode or b"ERROR:" in result.stderr or b"PASS frozen" not in result.stdout:
            raise RuntimeError("Frozen Windows comparison failed")
        print("PASS headless 4 synthetic envelopes, 6 resource pairs and negative controls")


if __name__ == "__main__":
    main()
