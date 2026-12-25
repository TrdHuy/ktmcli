"""Extract the last client that still held the GDScript rules, for comparisons.

The game itself only calls ktmcore. The tests in scripts/test_core_*.gd compare
it with the original GDScript, which is read from this pinned commit into
out/baseline. The module tests (scripts/test_client_app.gd, test_game_module.gd,
test_ui_module.gd) compare the client with the main.gd it replaced, read with
everything it used into out/truoc-module. Nothing there is part of the project
or of an export.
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
# Step 3b of the module refactor, the last commit where main.gd still ran on the same files.
# A pull request that changes the panels on purpose moves this to a commit of step 3b holding the same change.
MODULE_COMMIT = "3525ae5389540e778c95954f4f15a1ea810d8813"
MODULE_DEST = ROOT / "out/truoc-module"


def git(*args):
    return subprocess.run(["git", *args], cwd=ROOT, capture_output=True)


def pinned(sha, ref):
    commit = git("rev-parse", "-q", "--verify", sha + "^{commit}")
    if commit.returncode:
        # Shallow CI checkouts do not hold the commit.
        git("fetch", "-q", "--depth=1", "origin", ref).check_returncode()
        commit = git("rev-parse", "-q", "--verify", sha + "^{commit}")
        commit.check_returncode()
    return commit.stdout.decode().strip()


def extract(sha, dest, stamp, paths, keep, rewrite):
    done = dest / "commit"
    if done.exists() and done.read_text() == stamp:
        return
    archive = git("archive", sha, *paths)
    archive.check_returncode()
    shutil.rmtree(dest, ignore_errors=True)
    dest.mkdir(parents=True)
    with tarfile.open(fileobj=BytesIO(archive.stdout)) as tar:
        for entry in tar:
            path = keep(Path(entry.name)) if entry.isfile() else None
            if path is None:
                continue
            (dest / path).parent.mkdir(parents=True, exist_ok=True)
            (dest / path).write_text(rewrite(tar.extractfile(entry).read().decode()))
    done.write_text(stamp)
    print("PASS baseline", sha[:8], sum(1 for _ in dest.rglob("*.gd")), "scripts")


def rules():
    def keep(name):
        path = name.relative_to("client")
        return None if path.suffix != ".gd" or path.parts[0] == "tests" or path.name == "check.gd" else path

    def rewrite(source):
        # Scripts refer to each other inside this folder, other resources stay in the project,
        # where the pinned folders game, infra and ui are now under src.
        source = re.sub(r"res://([\w./-]+\.gd)\b", lambda match: f"{DEST}/{match[1]}", source)
        return re.sub(r"res://(game|infra|ui)/", r"res://src/\1/", source)

    sha = pinned(COMMIT, f"refs/tags/{TAG}:refs/tags/{TAG}")
    extract(sha, DEST, f"{sha} {DEST} src", ["client"], keep, rewrite)


def modules():
    def keep(name):
        if name == Path("scripts/legacy_main.gd"):
            return Path("main.gd")
        if name.parts[0] != "client" or "tests" in name.parts:
            return None
        return name.relative_to("client") if name.suffix in (".gd", ".tres", ".gdshader") else None

    def rewrite(source):
        return re.sub(r"res://((?:src|libs)/[\w./-]+\.(?:gd|tres|gdshader))\b",
                      lambda match: f"{MODULE_DEST}/{match[1]}", source)

    sha = pinned(MODULE_COMMIT, MODULE_COMMIT)
    extract(sha, MODULE_DEST, f"{sha} {MODULE_DEST}", ["client/src", "client/libs", "scripts/legacy_main.gd"], keep, rewrite)


def main():
    rules()
    modules()


if __name__ == "__main__":
    main()
