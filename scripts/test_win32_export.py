"""Check PE and actual PCK contents on Linux. Never start the executable."""
import os
from pathlib import Path
import subprocess
import tempfile

from export_win32 import export, inspect_exe


def run():
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        output = root / "build" / "game.exe"
        export(output, os.environ["GODOT_TPZ"])
        print("Files", {p.name: p.stat().st_size for p in output.parent.iterdir()})
        project = root / "probe"
        project.mkdir()
        (project / "project.godot").write_text("config_version=5\n")
        probe = Path(__file__).with_name("test_win32_pack.gd").resolve()
        result = subprocess.run([os.environ.get("GODOT", os.environ.get("G", "godot")), "--headless",
                                 "--path", str(project), "--quit-after", "5", "--script", str(probe),
                                 "--", str(output.with_suffix(".pck"))],
                                env=dict(PATH=os.environ["PATH"], HOME=tmp), timeout=30, capture_output=True)
        assert result.returncode == 0 and b"PASS PCK" in result.stdout and b"ERROR:" not in result.stderr, result.stderr[:400]
        # Corrupt only the temporary copy to ensure a 64-bit target would fail.
        with output.open("r+b") as binary:
            binary.seek(60)
            pe = int.from_bytes(binary.read(4), "little")
            binary.seek(pe + 4)
            binary.write(b"\x64\x86")
        try:
            inspect_exe(output)
        except ValueError as error:
            assert "i386" in str(error)
        else:
            raise AssertionError("x86-64 accepted")
        print("PASS pack layout, reject x86-64")


if __name__ == "__main__":
    run()
