"""One template index for map labels, motion sets and voices."""

from dataclasses import dataclass
from xml.etree import ElementTree

from inputs import read


@dataclass(frozen=True)
class Template:
    id: int
    resource: str
    name: str


def templates(reader=read):
    result = {}
    for filename, path in (("monster", "Monster"), ("npc", "NPCs/NPC")):
        source = ElementTree.fromstring(reader("Client", f"Assets/config/{filename}.xml"))
        for node in source.findall(path):
            row = node.attrib
            item = Template(int(row["ID"]), row["ResName"], row["Name"])
            result[item.id] = item
    return result
