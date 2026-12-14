"""Optional directional clips for server NPCs, monsters and the teleport sprite."""

import hashlib
import json
import os
import xml.etree.ElementTree as ET
from importlib.metadata import version
from io import BytesIO
from multiprocessing import Pool
from pathlib import Path

from inputs import read
from map_packs import DEST, blob, objects, pack

CACHE = Path("out/unit-cache")
FORMAT = f"idle1-{version('UnityPy')}-{version('Pillow')}"


def convert(oid):
    receipt = CACHE / (oid + "-" + FORMAT + ".json")
    if receipt.exists():
        doc = json.loads(receipt.read_bytes())
        if doc is None:
            return oid, None
        file = DEST / (doc["sha256"] + ".zip")
        if (
            file.is_file()
            and hashlib.sha256(file.read_bytes()).hexdigest() == doc["sha256"]
        ):
            return oid, doc
    import UnityPy
    from PIL import Image

    bundle = UnityPy.load(blob("ClientResources", oid))
    sprites = sorted(
        (entry.read() for entry in bundle.objects if entry.type.name == "Sprite"),
        key=lambda item: item.m_Name,
    )
    item = None
    if sprites:
        width = max(round(s.m_Rect.width) for s in sprites)
        height = max(round(s.m_Rect.height) for s in sprites)
        columns = max(1, min(2048 // (width + 2), len(sprites)))
        atlas = Image.new(
            "RGBA",
            (
                columns * (width + 2),
                ((len(sprites) + columns - 1) // columns) * (height + 2),
            ),
        )
        frames = []
        for i, sprite in enumerate(sprites):
            image = sprite.image.convert("RGBA")
            x, y = (i % columns) * (width + 2) + 1, (i // columns) * (height + 2) + 1
            atlas.paste(image, (x, y))
            pivot = sprite.m_Pivot
            frames.append(
                [
                    x,
                    y,
                    *image.size,
                    round(-pivot.x * image.width) - 160,
                    140 - round((1 - pivot.y) * image.height),
                ]
            )
        stream = BytesIO()
        atlas.save(stream, "PNG")
        item = pack(
            [
                ("clip.png", stream.getvalue()),
                ("poses.json", json.dumps(frames).encode()),
            ]
        )
    tmp = receipt.with_suffix(".tmp")
    tmp.write_text(json.dumps(item))
    os.replace(tmp, receipt)
    return oid, item


def optional_stand(path):
    folder, _, name = path.lower().rpartition("/")
    if folder != "resources/monsteractionset/passerby129" or not name.endswith(".unity3d"):
        return False
    return name.removesuffix(".unity3d").removesuffix("_0") in {"normalstand1","fightstand"}


def action_name(folder, action, available):
    base = f"{folder}/{action}.unity3d"
    if not action.endswith("_0") and optional_stand(base) and base not in available:
        if f"{folder}/{action}_0.unity3d" in available:
            return action + "_0"
    return action


ACTIONS = ("normalrun", "fightstand", "attack1", "attack2", "wound", "die")


def sources(motion="normalstand1"):
    definitions = ET.fromstring(read("Client", "Assets/config/monsteractionset.xml"))
    resources = {}
    for xml, tag in [("monster", "Monster"), ("npc", "NPCs/NPC")]:
        for row in ET.fromstring(read("Client", f"Assets/config/{xml}.xml")).findall(
            tag
        ):
            resources[row.attrib["ID"]] = row.attrib["ResName"]
    tree = {}
    for group in range(5):
        tree.update(objects("ClientResources", f"MonsterActionSet_{group}"))
    available = {k.split("/data/", 1)[1]: v for k, v in tree.items() if "/data/" in k}
    groups = {}
    for row in definitions.findall("Set"):
        key = row.attrib["ID"]
        folder = row.attrib["BundleDir"].lower()
        paths = []
        for i in range(8 if row.get("Use8Dir", "false").lower() == "true" else 1):
            suffix = f"_{i}" if row.get("Use8Dir", "false").lower() == "true" else ""
            action = action_name(folder, motion + suffix, available)
            paths.append(available.get(f"{folder}/{action}.unity3d"))
        groups[key] = paths
    resources["portal"] = "passerby164"
    return resources, groups


def build(motion="normalstand1"):
    CACHE.mkdir(exist_ok=True, parents=True)
    DEST.mkdir(exist_ok=True, parents=True)
    resources, groups = sources(motion)
    ids = sorted({oid for paths in groups.values() for oid in paths if oid})
    with Pool(processes=4, maxtasksperchild=64) as pool:
        entries = {}
        for i, (oid, doc) in enumerate(pool.imap(convert, ids), 1):
            if doc:
                entries[oid] = doc
            if i % 200 == 0:
                print(i, "clips", flush=True)
    published = {
        name: [entries.get(oid) for oid in group] for name, group in groups.items()
    }
    if motion=="normalstand1":
        assert published[resources["portal"]][0]
    prefix = "units" if motion=="normalstand1" else "units-"+motion
    tmp = DEST / (prefix+".tmp")
    tmp.write_text(
        json.dumps({"keys": resources, "clips": published}, separators=(",", ":"))
    )
    os.replace(tmp, DEST / (prefix+".json"))
    print(
        "PASS",
        len(resources) - 1,
        "actor IDs",
        len(entries),
        motion+" clips",
        len(ids) - len(entries),
        "empty",
    )


if __name__ == "__main__":
    import argparse
    parser = argparse.ArgumentParser()
    parser.add_argument("--actions", action="store_true", help="build all action sets and reuse cached clips")
    moves = ["normalstand1"]
    if parser.parse_args().actions:
        moves.extend(ACTIONS)
    for move in moves:
        build(move)
