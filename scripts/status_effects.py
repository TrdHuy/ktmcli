"""Skill atlas and status effect definitions."""

import json
import re
import xml.etree.ElementTree as ET

from inputs import read
from modifiers import symbols


def definitions():
    lookup = symbols()["names"]
    buffs = {}
    for node in ET.fromstring(read("Client", "Assets/config/buff.xml")).findall("Buff"):
        row = {
            k: int(node.attrib[k])
            for k in ("ID", "StateEffectID", "GroupID", "GroupOrder", "ActivatePeriod")
        }
        row.update(
            Name=node.attrib["Name"],
            Description=node.attrib["Desc"],
            Duration=float(node.attrib["Duration"]),
        )
        for k in ("IsPositive", "KeepOnDeath"):
            row[k] = int(node.attrib[k]) == 1
        for key in (
            "HP",
            "MP",
            "Vitality",
            "MinHPPercent",
            "MinMPPercent",
            "MinVitalityPercent",
        ):
            row[key] = int(node.get(key, -1))
        for key in ("Activate", "Period", "Timeout"):
            for support in (False, True):
                entries = []
                group = node.find("SupportBuff") if support else node
                for entry in group.find(key).findall("Property"):
                    props = {}
                    for name, value in entry.attrib.items():
                        if name not in lookup:
                            continue
                        match = re.search(r"\{(.*)\}", value.replace(" ", ""))
                        if match and len(match[1].split(",")) == 3:
                            props[str(lookup[name]["ID"])] = [
                                int(v) for v in match[1].split(",")
                            ]
                    data = {
                        "Type": int(entry.attrib["Type"]),
                        "TargetType": int(entry.attrib["TargetType"]),
                        "Properties": props,
                    }
                    if support:
                        data["SupportBuffID"] = 0
                    entries.append(data)
                row["Support" + key + "Buff" if support else key] = entries
        buffs[node.attrib["ID"]] = row
    return buffs


def build(out):
    import UnityPy

    bundle = UnityPy.load(
        read("ClientResources", "UI_0/Data/Resources/UI/Icon/SkillIcon.unity3d")
    )
    [sheet] = [o.read().image for o in bundle.objects if o.type.name == "Texture2D"]
    icons = {}
    for obj in bundle.objects:
        if obj.type.name != "Sprite":
            continue
        sprite = obj.read()
        assert sprite.m_RD.settingsRaw == 64
        rect = sprite.m_Rect
        icons[sprite.m_Name] = [
            int(rect.x),
            sheet.height - int(rect.y + rect.height),
            int(rect.width),
            int(rect.height),
        ]
    sheet.save(out / "skill_icons.png")
    (out / "effects.json").write_text(
        json.dumps(
            {"icons": icons, "buffs": definitions()},
            ensure_ascii=False,
            separators=(",", ":"),
        )
    )
