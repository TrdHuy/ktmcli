"""Convert the item definitions used by the client and the two icon atlases."""

import re
import json
import xml.etree.ElementTree as ET
from inputs import read

SOURCE = "Assets/Scripts/FSPlay/KiemVu/Loader/Loader_Item.cs"
TEXT = "Name IconBundleDir IconAtlasName Icon MapSpriteBundleDir MapSpriteAtlasName View Intro".split()
NUMBERS = (
    "Category Genre DetailType ParticularType Level SuiteID BindType Series Price ItemValue "
    "MakeCost ResMale ResFemale ScriptID ZhenSkillID NearbyZhenSkill FightPower"
).split()


def files():
    source = read("Client", SOURCE).decode("utf-8-sig")
    entries = re.findall(
        r"^\s*Loader.LoadItemFromPath\(bundle, Consts\.(\w+)\);", source, re.M
    )
    assert len(entries) == 33
    return [
        "Assets/config/items/" + name.lower().replace("_", "/") + ".xml"
        for name in entries
    ]


RANGES = tuple(f"PA{i}{end}" for i in (1, 2, 3) for end in ("Min", "Max"))
MAGIC = ("MagicName", "MagicLevel", "IsActive", "Index")
FIELDS = {
    "ListBasicProp": ("Index", "BasicPropType", *("BasicProp" + x for x in RANGES)),
    "ListReqProp": ("ReqPropType", "ReqPropValue"),
    "ListEnhance": ("EnhTimes", "EnhMAName", *("EnhMA" + x for x in RANGES)),
    "BookAttr": (
        *(
            s + "Init" + end
            for s in ("Str", "Dex", "Vit", "Eng")
            for end in ("Min", "Max")
        ),
        *(f"SkillID{i}" for i in range(1, 5)),
    ),
    "MedicineProp": ("MagicName", "Value"),
    "GreenProp": MAGIC,
    "HiddenProp": MAGIC,
    "RiderProp": ("RidePropType", *("RideProp" + x for x in RANGES)),
}
EXTRA = ("itemexp/signnetexp", "refine", "itemvaluecaculation")


def prop(node, name):
    if name in ("BasicPropType", "RidePropType", "MagicName", "EnhMAName"):
        return node.get(name, "")
    if name == "IsActive":
        return node.get(name, "false").lower() == "true"
    return int(
        node.get(name, -1 if name == "Index" and node.tag == "ListBasicProp" else 0)
    )


def attributes(node):
    result = {}
    for child in node:
        if child.tag not in FIELDS:
            continue
        row = {k: prop(child, k) for k in FIELDS[child.tag]}
        if child.tag == "BookAttr":
            result.setdefault("BookProperty", row)
        else:
            result.setdefault(child.tag, []).append(row)
    return result


def modifiers():
    rows = []
    sets = []
    for entry in ET.fromstring(
        read("Client", "Assets/config/items/magicattriblevel.xml")
    ):
        row = {k: entry.attrib[k] for k in ("Name", "Suffix", "MagicName")}
        for key in (
            "IsDarkness",
            "Level",
            "MA1Min",
            "MA1Max",
            "MA2Min",
            "MA2Max",
            "MA3Min",
            "MA3Max",
            "ItemValue",
            "Series",
        ):
            row[key] = int(entry.attrib[key])
        row["ReqLevel"] = float(entry.attrib["ReqLevel"])
        rows.append(row)
    for entry in ET.fromstring(
        read("Client", "Assets/config/items/suiteactiveprop.xml")
    ):
        row = {
            k: entry.attrib[k]
            for k in "Name Head Body Belt Weapon Foot Cuff Amulet Ring Necklace Pendant".split()
        }
        row["SuiteID"] = int(entry.attrib["SuiteID"])
        row["ListActive"] = [
            {
                "SuiteName": child.attrib["SuiteName"],
                **{
                    k: int(child.attrib[k])
                    for k in ("SuiteMAPA1", "SuiteMAPA2", "SuiteMAPA3")
                },
            }
            for child in entry.findall("ListActive")
        ]
        sets.append(row)
    return {"modifiers": rows, "sets": sets}


def extras():
    levels, recipes, values = (
        ET.fromstring(read("Client", f"Assets/config/items/{name}.xml"))
        for name in EXTRA
    )
    src = read(
        "Client", "Assets/Scripts/FSPlay/KiemVu/Entities/Enumerations.cs"
    ).decode("utf-8-sig")
    detail = src.split("public enum KE_ITEM_EQUIP_DETAILTYPE")[1].split("}")[0]
    types = {k: int(v) for k, v in re.findall(r"(equip_\w+)\s*=\s*(\d+)", detail)}

    def parse(key, value):
        if key == "EquipType":
            return types[value]
        if key in ("NameColor", "MagicName"):
            return value
        if key == "ListValue":
            return [int(v) for v in value.split(" ")]
        return int(value)

    def rows(root):
        result = {}
        for elem in root:
            if elem.tag == "Magic_Combine_Def":
                result[elem.tag] = rows(elem)
            else:
                result.setdefault(elem.tag, []).append(
                    {k: parse(k, v) for k, v in elem.attrib.items()}
                )
        return result

    prices = rows(values)
    # The pinned parser visits the equipment type rates twice, in source order.
    prices["List_Equip_Type_Rate"] *= 2
    return {
        "levels": {
            node.attrib["Level"]: {
                k: int(node.attrib[k]) for k in ("Level", "UpgardeExp", "Value")
            }
            for node in levels.findall("SingNetExp")
        },
        "recipes": [
            dict(
                RecipeItemID=int(n.attrib["RefineId"]),
                SourceEquipID=int(n.attrib["SourceItem"]),
                ProductEquipID=int(n.attrib["ProduceItem"]),
                Fee=int(n.attrib["Fee"]),
            )
            for n in recipes.findall("Refine")
        ],
        "values": prices,
        **modifiers(),
    }


def definitions():
    items = {}
    for path in files():
        for node in ET.fromstring(read("Client", path)):
            key = int(node.attrib["ItemID"])
            assert key not in items
            data = {"ItemID": key, **{name: node.get(name, "") for name in TEXT}}
            for name in NUMBERS:
                data[name] = int(node.get(name, 0 if name == "Level" else -1))
            data["IsArtifact"] = node.get("IsArtifact", "false").lower() == "true"
            data["IsEquip"] = 1 <= data["Genre"] <= 4
            data["IsMedicine"] = data["Genre"] == 17
            data["IsScriptItem"] = data["Genre"] == 18 and data["ScriptID"] != -1
            data.update(attributes(node))
            items[key] = data
    return items


def build(out):
    import UnityPy

    catalog = definitions()
    icons = {}
    for i in (1, 2):
        bundle = f"Icon/EquipIcon{i}.unity3d"
        asset = UnityPy.load(
            read("ClientResources", "UI_0/Data/Resources/UI/" + bundle)
        )
        sprites = sorted(
            (o.read() for o in asset.objects if o.type.name == "Sprite"),
            key=lambda s: s.m_Name,
        )
        [sheet] = [o.read().image for o in asset.objects if o.type.name == "Texture2D"]
        for sprite in sprites:
            assert sprite.m_RD.settingsRaw == 64
            rect = sprite.m_Rect
            x, y, w, h = (
                int(rect.x),
                sheet.height - int(rect.y + rect.height),
                int(rect.width),
                int(rect.height),
            )
            assert 0 <= x < x + w <= sheet.width and 0 <= y < y + h <= sheet.height
            icons[bundle + "/" + sprite.m_Name] = [i, x, y, w, h]
        sheet.save(out / f"items{i}.webp", lossless=True, exact=True)
    from drop_art import build_drops
    build_drops(out, icons)
    missing = sum(
        row["IconBundleDir"] + "/" + row["Icon"] not in icons
        for row in catalog.values()
    )
    print("Item totals", len(catalog), len(icons), missing, "unmatched", flush=True)
    for key, data in [("items", catalog), ("upgrades", extras()), ("icons", icons)]:
        (out / (key + ".json")).write_text(
            json.dumps(data, ensure_ascii=False, separators=(",", ":"))
        )
