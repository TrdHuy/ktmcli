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
    assert re.findall(r"MaxSpawnEachFrame: (\d+)", scene) == ["10", "10"]
    limits = {key: [int(initial), int(limit)] for key, initial, limit in models}
    assert len(limits) == len(models) == 26
    assert [int(row[0]) for row in renders] == list(range(10))
    return {"pools": limits, "renders": [[int(n), bool(int(on))] for _, n, on in renders]}


def check_calls(pools):
    # Several historical calls survive only inside block comments.
    pattern = r"Object2DFactory\.|KT(UIElement|Object)PoolManager"
    paths = git("Client", "grep", "-l", "-E", pattern, CLIENT, "--", "Assets/Scripts/*.cs")
    calls = Counter()
    allocations = Counter()
    lifecycle = Counter()
    for entry in paths.decode().splitlines():
        text = read("Client", entry.split(":", 1)[1]).decode("utf-8-sig")
        source = re.sub(r"/\*.*?\*/|//[^\n]*", "", text, flags=re.S)
        for manager, action in re.findall(r"KT(UIElement|Object)PoolManager\.Instance\.(\w+)", source):
            if action != "Instantiate":
                lifecycle[manager, action, Path(entry).stem] += 1
        calls.update(re.findall(r"Object2DFactory\.(Make\w+)\s*\(", source))
        for match in re.finditer(r'KT(UIElement|Object)PoolManager\.Instance\.Instantiate(?:<[^>]+>)?\(([^)]*)\)', source):
            key = match[2].strip('"')
            assert key in pools and key.startswith("UI") == (match[1] == "UIElement"), key
            allocations[key] += 1
    # Two serialized controls have no live allocation site at this revision.
    assert pools.keys() - allocations.keys() == {"UITextLeaderDamageTakenCrit", "UIRoleHeaderChat"}
    assert {k: v for k, v in allocations.items() if v > 1} == {
        "UIMinimapReference": 3, "UIMonsterHeader": 2, "UITextMiss": 6,
        "UITextLeaderDamage": 2, "UITextLeaderDamageCrit": 2, "Bullet": 3,
    }, allocations
    # Name-based replacement happens before acquiring the next instance.
    # NPC cleanup can also return an object through its release callback.
    owners = ["GScene_" + kind for kind in (
        "Bot", "DynamicArea", "GoodsPack", "GrowPoint", "Leader", "Monster", "NPC", "NPC", "OtherRoles"
    )]
    actions = [kind + "_Action" for kind in (
        "Character", "Effect", "Item", "Monster", "Bullet", "ExplodeEffect", "Teleport"
    )]
    expected = Counter(("Object", "FindSpawn", name) for name in owners)
    expected.update(("Object", "ReturnToPool", name) for name in
                    owners + actions + ["AudioPlayer", "SpriteTrailRenderer", "SpriteTrailRenderer"])
    expected.update(("UIElement", "ReturnToPool", "UI" + name) for name in (
        "FlyingText", "ItemHeader", "MinimapReference", "MonsterHeader", "RoleHeader",
        "RoleHeaderChat", "RoleShopName"
    ))
    expected["Object", "ClearPool", "KTResourceManager"] = 1
    assert lifecycle == expected, (lifecycle - expected, expected - lifecycle)
    print("PASS scene lifecycle sites", sum(lifecycle.values()))
    print("PASS scene allocation sites", sum(allocations.values()), "models", len(allocations))
    assert calls == {"MakeRolePreview": 3, "MakeEffect": 1, "MakeDebugObject": 1, "MakeSelectTargetDeco": 1}, calls


def check(godot):
    settings = scene_settings()
    check_calls(settings["pools"])
    with tempfile.TemporaryDirectory() as tmp:
        fixture = Path(tmp) / "limits.json"
        fixture.write_text(json.dumps(settings))
        result = subprocess.run(
            [godot, "--headless", "--path", HERE.parent / "client", "--script",
             HERE / "test_scene_pools.gd", "--", fixture],
            env=dict(os.environ, XDG_DATA_HOME=tmp, HOME=tmp), timeout=30,
            text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        print(result.stdout, end="")
        assert result.returncode == 0 and "ERROR" not in result.stdout and "PASS scene pools" in result.stdout


if __name__ == "__main__":
    check(os.environ.get("G", "godot"))
