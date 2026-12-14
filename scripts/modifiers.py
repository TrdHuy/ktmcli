"""Resolve the client symbol table at package time."""
import re
import xml.etree.ElementTree as ET

from inputs import read


def symbols():
    names, ids = {}, {}
    xml = ET.fromstring(read("Client", "Assets/config/propertydictionary.xml"))
    for node in xml.findall("Property"):
        raw = node.attrib
        title = raw["Description"].replace("&lt;", "<").replace("&gt;", ">")
        title = title.replace("<color>", "</color>").replace("%%", "%")
        parts = iter(range(title.count("%s")))
        name = raw["SymbolName"]
        assert raw.get("Type", "KMagicAttrib") == "KMagicAttrib"
        names[name] = ids[raw["ID"]] = {
            "ID": int(raw["ID"]),
            "Type": 8,
            "SymbolName": name,
            "Name": raw["Name"],
            "Description": re.sub("%s", lambda _: "{" + str(next(parts)) + "}", title),
            "IsPercent": raw["IsPercent"].lower() == "true",
        }
    return {"names": names, "ids": ids}
