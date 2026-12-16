"""Convert only the pinned travel definitions, preserving XML edge order."""
import xml.etree.ElementTree as ET

from inputs import read


def travel_data():
    root = ET.fromstring(read("Client", "Assets/config/autopath.xml"))
    maps = ET.fromstring(read("Client", "Assets/config/mapconfig.xml"))
    ids = list(dict.fromkeys(int(node.attrib["ID"]) for node in maps.findall("Map")))
    groups = {}
    for node in root.findall("MapGroup/Group"):
        groups[int(node.attrib["ID"])] = {
            "name": node.attrib["Name"],
            "maps": list(map(int, node.attrib["MapList"].split(";"))),
        }

    def edge(node, weight):
        keys = ["FromMapCode", "ToMapCode", "PosX", "PosY", "ToX", "ToY"]
        return [int(node.attrib[k]) for k in keys] + [weight]

    # Keep shared expansion sets once. Loading a second item reuses the same edges.
    sets = []
    items = {}
    for item in root.findall("TeleportItem/Item"):
        rows = []
        for node in item.findall("Node"):
            row = edge(node, 1)
            start = row[0]
            sources = groups[start]["maps"] if start < 0 else ids if start == 0 else [start]
            rows.extend([origin, *row[1:]] for origin in sources)
        for key in item.attrib["IDList"].split(";"):
            items.setdefault(int(key), []).append(len(sets))
        sets.append(rows)
    return {
        "groups": groups,
        "sets": sets,
        "items": items,
        "common": [edge(n, 10) for n in root.findall("TransferNPC/Node")]
        + [edge(n, 100) for n in root.findall("Teleport/Node")],
    }
