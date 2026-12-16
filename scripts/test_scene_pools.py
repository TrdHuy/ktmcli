"""Check client display limits and active scene factories against the pinned scene."""
import json
import os
import re
import subprocess
import tempfile
from collections import Counter
from pathlib import Path

from inputs import CLIENT, git, read

HERE = Path(__file__).resolve().parent


def scene_settings():
    scene = read("Client", "Assets/Scenes/MainGame.unity").decode()
    models = re.findall(r"    Name: (\w+)\s+SpawnCount: (\d+)\s+Expandable: 1\s+MaxSpawn: (\d+)", scene)
    renders = re.findall(r"  - Type: (\d+)\s+MaxRenderPerFrame: (\d+)\s+EnableFrameRender: ([01])", scene)
    limits = {key: [int(initial), int(limit)] for key, initial, limit in models}
    assert len(limits) == len(models) == 26
    assert [int(row[0]) for row in renders] == list(range(10))
    return {"pools": limits, "renders": [[int(n), bool(int(on))] for _, n, on in renders]}


def check_calls():
    # Several historical calls survive only inside block comments.
    paths = git("Client", "grep", "-l", "-F", "Object2DFactory.", CLIENT, "--", "Assets/Scripts/*.cs")
    calls = Counter()
    for entry in paths.decode().splitlines():
        text = read("Client", entry.split(":", 1)[1]).decode("utf-8-sig")
        source = re.sub(r"/\*.*?\*/|//[^\n]*", "", text, flags=re.S)
        calls.update(re.findall(r"Object2DFactory\.(Make\w+)\s*\(", source))
    assert calls == {"MakeRolePreview": 3, "MakeEffect": 1, "MakeDebugObject": 1, "MakeSelectTargetDeco": 1}, calls


def check(godot):
    check_calls()
    with tempfile.TemporaryDirectory() as tmp:
        fixture = Path(tmp) / "limits.json"
        fixture.write_text(json.dumps(scene_settings()))
        result = subprocess.run(
            [godot, "--headless", "--path", HERE.parent / "client", "--script",
             HERE / "test_scene_pools.gd", "--", fixture],
            env=dict(os.environ, XDG_DATA_HOME=tmp, HOME=tmp), timeout=30,
            text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        print(result.stdout, end="")
        assert result.returncode == 0 and "ERROR" not in result.stdout and "PASS scene pools" in result.stdout


if __name__ == "__main__":
    check(os.environ.get("G", "godot"))
