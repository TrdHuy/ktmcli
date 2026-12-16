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


def source(path):
    return read("Client","Assets/Scripts/FSPlay/KiemVu/"+path+".cs").decode("utf-8-sig")


def enum_ids(text, name):
    body = text.split("public enum "+name,1)[1].split("{",1)[1]
    body = re.sub(r"//[^\n]*", "", body).split("}",1)[0]
    ids = {}
    number = -1
    for entry in body.split(","):
        key, sep, expr = entry.strip().partition("=")
        if not key:
            continue
        if sep:
            number = sum(ids[x] if x in ids else int(x,0) for x in map(str.strip, expr.split("+")))
        else:
            number += 1
        ids[key.strip()] = number
    return ids


def formats():
    ids = enum_ids(source("Entities/KMagicAttrib"),"MAGIC_ATTRIB")
    states = enum_ids(source("Entities/Enumerations"),"KE_STATE")
    method = source("Logic/Global/KTGlobal_Skill").split("private static string GetSeriesStateText(",1)[1].split("\n        }",1)[0]
    labels = {str(states[k]):v for k,v in re.findall(r'case KE_STATE\.(\w+):\s*\{\s*return "([^"]*)";',method)}
    code = source("Logic/Global/KTGlobal_MagicAttrib")
    pattern = (r"case MAGIC_ATTRIB\.(\w+):\s*result = string.Format\(PropertyDefine.PropertiesByID"
               r"\[\(int\) MAGIC_ATTRIB\.(\w+)\].Description(.*)\);")
    rules = {}
    operations = {"(-v0).AttributeToString()":"neg", "v1 * v2":"product",
                  "KTGlobal.GetSeriesStateText((KE_STATE) v0)":"state",
                  'v2 == 1 ? "ngoại" : v2 == 2 ? "nội" : "nội ngoại"':"channel"}
    for i in range(3):
        operations["v%d"%i] = str(i)
        operations["v%d.AttributeToString()"%i] = "+%d"%i
        for rate in (18,100):
            operations["Utils.Truncate(v%d / %df, 1)"%(i,rate)] = "%d/%d"%(i,rate)
    for key, template, args in re.findall(pattern,code):
        args = re.sub(r"attrib.nValue\[(\d)\]",r"v\1",args)
        fields = re.findall(r", (Utils.Truncate\([^)]+\)|[^,]+)",args)
        assert args == "".join(", "+field for field in fields)
        rules[str(ids[key])] = [str(ids[template]),[operations[field] for field in fields]]
    assert len(rules)==code.count("case MAGIC_ATTRIB.") and len(labels)==method.count("case KE_STATE.")
    return {"rules":rules,"states":labels}


def gameplay_codes():
    filenames = [
        "GameEngine/Logic/Enumeration.cs",
        "KiemVu/Entities/Enumerations.cs",
        "GameEngine/Network/Protocol/TCPConsts.cs",
    ]
    result = {}
    for filename in filenames:
        text = read("Client","Assets/Scripts/FSPlay/"+filename).decode("utf-8-sig")
        text = re.sub(r"//[^\n]*|/\*.*?\*/", "", text, flags=re.S)
        for name in re.findall(r"public\s+enum\s+(\w+)", text):
            if name in result:
                raise ValueError("Duplicate enum " + name)
            result[name] = enum_ids(text, name)
    return result
