"""Read each map's configuration from Extension, the copy the game server runs on."""

import xml.etree.ElementTree as ET
from functools import lru_cache

from inputs import REPOS, git
from monster_catalog import templates

ROOT = "Config/MapConfig"
REQUIRED = {"obs.txt", "blur.txt", "obs.xml", "npcs.xml", "teleports.xml", "monsters.xml", "zones.xml", "mapsetting.xml"}
# Every other file in a map folder stays on the server.
FILES = REQUIRED | {"growpoints.xml"}


@lru_cache(None)
def folders():
    """Blob of every usable file, by map code and file name in lower case."""
    result = {}
    for line in git("Extension", "ls-tree", "-r", REPOS["Extension"], "--", ROOT).decode().splitlines():
        meta, path = line.split("\t")
        code, _, name = path.lower().removeprefix(ROOT.lower() + "/").partition("/")
        if name in FILES:
            if name in result.setdefault(code, {}):
                raise ValueError(f"Ambiguous map file {path}")
            result[code][name] = meta.split()[-1]
    return result


@lru_cache(None)
def config(code):
    files = folders().get(code.lower(), {})
    if not REQUIRED <= files.keys():
        raise ValueError(f"Extension lacks {sorted(REQUIRED - files.keys())} for map {code}")
    return {name: git("Extension", "cat-file", "blob", oid) for name, oid in files.items()}


def suspects(jobs):
    """Maps sharing one wall grid although their artwork differs.

    The grid follows the artwork, so all but one of them hold a copied file.
    """
    grids = {}
    for key, tiles, code in jobs:
        grids.setdefault(folders()[code.lower()]["obs.txt"], {}).setdefault(tuple(tiles), []).append(key)
    return [sorted(key for keys in art.values() for key in keys) for art in grids.values() if len(art) > 1]


def actor_names():
    return {key: row.name for key, row in templates().items()}


def markers(config, names):
    result = {"npc": [], "monster": [], "gather": [], "portal": []}
    for key, filename, tag in [
        ("npc", "npcs", "NPC"),
        ("monster", "monsters", "Monster"),
        ("gather", "growpoints", "GrowPoint"),
        ("portal", "teleports", "Teleport"),
    ]:
        if key == "gather" and filename + ".xml" not in config:
            continue
        root = ET.fromstring(config[filename + ".xml"])
        for node in root.findall(tag + "s/" + tag):
            attrs = node.attrib
            if key == "npc" and int(attrs.get("VisibleOnMinimap", 0)) != 1:
                continue
            code = int(attrs["Code"])
            name = names.get(code, "")
            if key == "npc" and "Name" in attrs:
                name = attrs.get("MinimapName") or attrs["Name"]
            elif key == "gather":
                name = attrs["Name"] or name
            elif key == "portal":
                name = attrs["Tip"]
            prefix = "Pos" if key == "gather" else ""
            item = [code, name, int(attrs[prefix + "X"]), int(attrs[prefix + "Y"])]
            if key == "portal":
                item.extend(int(attrs[field]) for field in ("To", "Key", "ToX", "ToY", "Radius"))
            result[key].append(item)
    if "zones.xml" in config:
        zones = ET.fromstring(config["zones.xml"])
        locations = [
            [0, node.attrib["Name"], int(node.attrib["X"]), int(node.attrib["Y"])]
            for node in zones.findall("Zones/Zone")
        ]
        if locations:
            result["zone"] = locations
    return result
