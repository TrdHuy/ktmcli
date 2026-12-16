"""Resolve only XML asset declarations from the pinned client, never runtime secrets."""

from functools import lru_cache
import re

from inputs import CLIENT, git

SOURCE = "Assets/Scripts/FSPlay/GameEngine/Logic/Consts.cs"
CATALOGS = (
    "XML_MAP_FILE", "XML_WORLDMAP_FILE", "XML_COLONYMAP_FILE", "XML_CROSSSERVERMAP_FILE",
    "XML_ROLE_TITLE", "XML_OFFICE_TITLE", "XML_MANTLE_TITLE", "XML_REPUTE", "XML_LIFESKILL",
)
EXTRAS = ("SignetExp", "EquipRefineRecipe", "ItemValueCalculation")


def declarations(source):
    paths = {}
    for name, entry in re.findall(
        rb'^\s*public const string (\w+)\s*=\s*"Assets/Config/([a-zA-Z0-9_./]+\.xml)";',
        source, re.M,
    ):
        if any(part in (b"", b".", b"..") for part in entry.split(b"/")):
            raise ValueError("Invalid XML asset path")
        key = name.decode("ascii")
        if key in paths:
            raise ValueError("Duplicate XML asset declaration")
        paths[key] = "Assets/config/" + entry.decode("ascii").lower()
    return paths


@lru_cache(maxsize=1)
def _assets():
    return declarations(git("Client", "show", f"{CLIENT}:{SOURCE}"))


def xml_path(name):
    return _assets()[name]
