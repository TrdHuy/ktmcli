"""Stage tracked client code without user editor settings or export credentials."""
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
    assert 'run/main_scene="res://main.tscn"' in (game / "project.godot").read_text()
    env = dict(PATH=os.environ["PATH"], HOME=str(folder), XDG_CONFIG_HOME=str(folder / "config"),
               XDG_DATA_HOME=str(folder / "data"), XDG_CACHE_HOME=str(folder / "cache"))
    return env, [os.environ.get("GODOT", os.environ.get("G", "godot")), "--headless", "--path", str(game)]
