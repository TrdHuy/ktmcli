"""Resolve frame layers and part locations from the pinned character tables."""
import xml.etree.ElementTree as ET

from inputs import SORT, read


def pieces():
    root = ET.fromstring(read("Client","Assets/config/characteractionset.xml"))
    result = {}
    groups = [(sex+kind, f"{sex}/{kind}") for sex in ("Male","Female")
              for kind in ("Armor","Head","Mantle","Weapon")]
    for name,path in [*groups,("Rider","Rider")]:
        names, codes = {}, {}
        for node in root.findall(path+"/Set"):
            part = dict(Code=int(node.attrib["Code"]),ID=node.attrib["ID"],BundleDir=node.attrib["BundleDir"])
            names[part["ID"]] = codes[part["Code"]] = part
        result[name] = names
        result[name+"ByCode"] = codes
    return result


def layers():
    root = ET.fromstring(read("Client", SORT))
    return {sex: {a.attrib["Name"]: {
            tag: {int(n.attrib["ID"]): list(map(int,n.attrib["Values"].split(",")))
                  for n in a.findall(tag+"/"+tag[:-1])}
            for tag in ("Layers","Dirs")} for a in root.findall(sex+"/Action")}
            for sex in ("Male","Female")}


def position(actions, action, frame, direction, part):
    entry = actions.get(action, {"Layers":{},"Dirs":{}})
    row = entry["Layers"].get(frame & 255,entry["Dirs"].get(direction & 255,[]))
    if part not in row:
        row = actions.get("DEFAULT",{}).get("Dirs",{}).get(direction & 255,[])
    return row.index(part) if part in row else -1
