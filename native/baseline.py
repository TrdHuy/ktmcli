"""Extract the last client that still held the GDScript rules, for comparisons.

The game itself only calls ktmcore. The tests in scripts/test_core_*.gd compare
it with the original GDScript, which is read from this pinned commit into
out/baseline. Nothing there is part of the project or of an export.
"""
from io import BytesIO
from pathlib import Path
import re
import shutil
import subprocess
import tarfile

ROOT = Path(__file__).resolve().parents[1]
COMMIT = "cab77eea"
TAG = "baseline/gdscript-20261218"
DEST = ROOT / "out/baseline"


def git(*args):
    return subprocess.run(["git", *args], cwd=ROOT, capture_output=True)


def main():
    commit = git("rev-parse", "-q", "--verify", COMMIT + "^{commit}")
    if commit.returncode:
        # Shallow CI checkouts do not hold the commit.
        git("fetch", "-q", "--depth=1", "origin", f"refs/tags/{TAG}:refs/tags/{TAG}").check_returncode()
        commit = git("rev-parse", "-q", "--verify", COMMIT + "^{commit}")
        commit.check_returncode()
    sha = commit.stdout.decode().strip()
    stamp = DEST / "commit"
    if stamp.exists() and stamp.read_text() == f"{sha} {DEST} src":
        return
    archive = git("archive", sha, "client")
    archive.check_returncode()
    shutil.rmtree(DEST, ignore_errors=True)
    DEST.mkdir(parents=True)
    with tarfile.open(fileobj=BytesIO(archive.stdout)) as tar:
        for entry in tar:
            path = Path(entry.name).relative_to("client")
            if not entry.isfile() or path.suffix != ".gd" or path.parts[0] == "tests" or path.name == "check.gd":
                continue
            # Scripts refer to each other inside this folder, other resources stay in the project,
            # where the pinned folders game, infra and ui are now under src.
            source = re.sub(r"res://([\w./-]+\.gd)\b", lambda match: f"{DEST}/{match[1]}",
                            tar.extractfile(entry).read().decode())
            source = re.sub(r"res://(game|infra|ui)/", r"res://src/\1/", source)
            (DEST / path).parent.mkdir(parents=True, exist_ok=True)
            (DEST / path).write_text(source)
    stamp.write_text(f"{sha} {DEST} src")
    print("PASS baseline", sha[:8], sum(1 for _ in DEST.rglob("*.gd")), "scripts")


if __name__ == "__main__":
    main()
