"""Compare published local files with Extension, read through the Unity map loader."""

import hashlib
import json
import shutil
import subprocess
import tempfile
import zipfile
from pathlib import Path

from inputs import read
from map_packs import DEST, plan
from region_data import config, markers, suspects


def reference(root, configs):
    folder = "Assets/Scripts/FSPlay/"
    src = read("Client", folder + "GameEngine/Scene/GScene_Load.cs").decode("utf-8-sig")
    utilities = read("Client", folder + "GameEngine/Logic/Global.cs").decode("utf-8-sig")
    start = utilities.index("public static GTeleport GetTeleport(")
    portal = utilities[start:utilities.index("\n        }", start)+10]
    models = read("Client", folder + "KiemVu/Loader/Loader_Monster.cs").decode(
        "utf-8-sig"
    )
    entity = read("Client", folder + "KiemVu/Entities/Config/MonsterDataXML.cs").decode(
        "utf-8-sig"
    )
    parts = [
        "using System; using System.Xml.Linq; using System.Collections.Generic;",
        "using KiemVu.Entities.Config; namespace KiemVu.Entities.Config {",
        entity[entity.index("public class MonsterDataXML") :].rstrip()[:-1],
        "}",
        "static partial class Loader {",
        models[
            models.index(
                "public static Dictionary<int, MonsterDataXML>"
            ) : models.index("#region MonsterActionSet")
        ],
        "} partial class Probe {",
        portal,
    ]
    for name in ["NPCList", "MonsterList", "GrowPointList", "Zone"]:
        start = src.index("private void LoadMinimap" + name + "(")
        parts.append(src[start : src.index("\n        }", start) + 10])
    (root / "Source.cs").write_text("\n".join(parts + ["}"]))
    shutil.copy("scripts/reference/Markers.cs", root)
    (root / "Test.csproj").write_text(
        '<Project Sdk="Microsoft.NET.Sdk"><PropertyGroup><OutputType>Exe</OutputType>'
        "<TargetFramework>net8.0</TargetFramework></PropertyGroup></Project>"
    )
    (root / "NuGet.Config").write_text(
        "<configuration><packageSources><clear/></packageSources></configuration>"
    )
    for filename in ("monster.xml", "npc.xml"):
        (root / filename).write_bytes(read("Client", "Assets/config/" + filename))
    for key, config in configs.items():
        path = root / "maps" / str(key)
        path.mkdir(parents=True)
        for name, body in config.items():
            if name.endswith(".xml"):
                (path / name).write_bytes(body)
    subprocess.run(["dotnet", "build", "-c", "Release"], cwd=root, check=True)
    output = subprocess.check_output(
        ["dotnet", "bin/Release/net8.0/Test.dll"], cwd=root
    )
    return [json.loads(line) for line in output.splitlines()]


def checked(item):
    path = DEST.parent / item["url"]
    assert path == DEST / (item["sha256"] + ".zip")
    assert path.stat().st_size == item["size"]
    assert hashlib.sha256(path.read_bytes()).hexdigest() == item["sha256"]
    return path


def main():
    sample = [(1, ["a"], "shiguzhen"), (2, ["a"], "shiguzhen"), (3, ["b"], "shiguzhen")]
    assert suspects(sample) == [[1, 2, 3]] and not suspects(sample[:2])
    jobs = list(plan())
    configs = {key: config(code) for key, _, code in jobs}
    with tempfile.TemporaryDirectory() as tmp:
        rows = reference(Path(tmp), configs)
    assert len(rows) == len(jobs) == 196
    totals = {"npc": 0, "monster": 0, "gather": 0, "portal": 0}
    zone_count = 0
    seen = set()
    sizes = {key: len(tiles) for key, tiles, _ in jobs}
    for row in rows:
        key = row["id"]
        doc = json.loads((DEST / f"{key}.json").read_text())
        assert doc["map"] == key
        with zipfile.ZipFile(checked(doc["grid"])) as grid:
            # Scripts, spawn rules and safe areas must never leave the server.
            assert set(grid.namelist()) == {"land.bin", "zones.bin", "points.json"}
            assert grid.read("land.bin") == configs[key]["obs.txt"]
            assert grid.read("zones.bin") == configs[key]["blur.txt"]
            points = json.loads(grid.read("points.json"))
            assert [p[1:] for p in points.get("zone", [])] == row["zone"], key
            zone_count += len(row["zone"])
            for category in totals:
                totals[category] += len(points[category])
                if category == "portal":
                    assert points[category] == row[category] == markers(configs[key], {})[category], key
                    assert all(0 <= p[5] <= 255 and p[8] >= 0 for p in points[category])
                else:
                    assert [p[1:] for p in points[category]] == row[category], (
                        key,
                        category,
                    )
        if doc["images"]["sha256"] not in seen:
            with zipfile.ZipFile(checked(doc["images"])) as images:
                assert images.testzip() is None
                assert set(images.namelist()) == {
                    f"t{i}.webp" for i in range(1, sizes[key] + 1)
                }
            seen.add(doc["images"]["sha256"])
    print("PASS", len(rows), "maps", len(seen), "terrain packs", totals, zone_count, "zone labels")


if __name__ == "__main__":
    main()
