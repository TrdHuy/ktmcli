"""Stage tracked client code and the built ktmcore libraries, without user
editor settings or export credentials."""
import os
from pathlib import Path
import shutil
import subprocess

HERE = Path(__file__).resolve().parent.parent


def stage(folder):
    game = folder / "client"
    tracked = subprocess.check_output(["git", "ls-files", "-z", "client"], cwd=HERE)
    for name in tracked.decode().split("\0"):
        if name:
            target = folder / name
            target.parent.mkdir(exist_ok=True, parents=True)
            shutil.copyfile(HERE / name, target)
    # The libraries and the startup list come from native/build.sh.
    core = Path("client/src/infra/platform/ktmcore")
    built = [item for item in (HERE / core).iterdir() if item.suffix in (".so", ".dylib", ".wasm", ".xcframework")]
    if not built:
        raise RuntimeError("Run native/build.sh first")
    for item in built:
        (shutil.copytree if item.is_dir() else shutil.copyfile)(item, folder / core / item.name)
    (game / ".godot").mkdir(exist_ok=True)
    (game / ".godot/extension_list.cfg").write_text("res://src/infra/platform/ktmcore/ktmbridge.gdextension\n")
    assert 'run/main_scene="res://app/main.tscn"' in (game / "project.godot").read_text()
    env = dict(PATH=os.environ["PATH"], HOME=str(folder), XDG_CONFIG_HOME=str(folder / "config"),
               XDG_DATA_HOME=str(folder / "data"), XDG_CACHE_HOME=str(folder / "cache"))
    return env, [os.environ.get("GODOT", os.environ.get("G", "godot")), "--headless", "--path", str(game)]
