"""Exercise the Android resource export and optional sprite/audio conversion in a disposable folder."""
import argparse
from contextlib import chdir
import hashlib
from io import BytesIO
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import wave
from zipfile import ZipFile

HERE = Path(__file__).resolve().parent.parent


def android(folder):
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
    editor = [os.environ.get("GODOT", "godot"), "--headless", "--path", str(game)]
    output = folder / "game.zip"
    for action in (["--import"], ["--export-pack", "Android", str(output)]):
        result = subprocess.run(editor + action, env=env, capture_output=True, timeout=90)
        if result.returncode or b"ERROR:" in result.stderr:
            raise RuntimeError(result.stderr.decode(errors="replace")[:600])
    with ZipFile(output) as archive:
        assert archive.testzip() is None
        names = set(archive.namelist())
        assert {"project.binary", "main.tscn.remap", "main.gdc", "infra/network/driver/session.gdc"} <= names
        assert not any(name.startswith(("tests/", "check.", "infra/network/loopback.")) for name in names)
        assert not any(name.endswith((".unity3d", ".zip", ".apk")) for name in names)
        print("PASS Android resource pack", len(names), "entries, main scene and session, no QA scripts")


def bundles(folder):
    from PIL import Image
    import UnityPy
    import drop_art
    import inputs
    import unit_audio

    inputs.ROOT = inputs.ROOT.resolve()
    icons = {}
    drop_art.build_drops(folder, icons)
    source = UnityPy.load(inputs.read("ClientResources", "Item_0/Data/" + drop_art.BUNDLE))
    [sheet] = [obj.read().image for obj in source.objects if obj.type.name == "Texture2D"]
    with Image.open(folder / "items3.webp") as packed:
        assert sheet.size == packed.size and sheet.convert("RGBA").tobytes() == packed.convert("RGBA").tobytes()
    pivots = json.loads((folder / "drop_pivots.json").read_text())
    assert pivots.keys() <= icons.keys()
    assert len(icons) == sum(obj.type.name == "Sprite" for obj in source.objects)
    with chdir(folder):
        unit_audio.build()
        index = json.loads((unit_audio.DEST / "voices.json").read_text())
        assert index["clips"]
        for spec in index["clips"].values():
            data = (Path("out") / spec["url"]).read_bytes()
            assert len(data) == spec["size"] and hashlib.sha256(data).hexdigest() == spec["sha256"]
            with ZipFile(BytesIO(data)) as archive, wave.open(BytesIO(archive.read("cue.wav"))) as clip:
                assert clip.getnframes() > 0 and clip.getframerate() > 0
    print("PASS sprite atlas", len(icons), "sprites,", len(pivots), "custom pivots and",
          len(index["clips"]), "WAV packs")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--bundles", action="store_true", help="also read the pinned private bundle fixtures")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as tmp:
        android(Path(tmp))
        if args.bundles:
            bundles(Path(tmp))
