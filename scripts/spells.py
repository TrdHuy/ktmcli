"""Level curves and combat definitions in the pinned XML catalog."""

from ctypes import c_float
import re
import xml.etree.ElementTree as ET

from inputs import read
from modifiers import symbols

FILES = [
    "propertydictionary",
    "skillpropertieslua",
    "skilldata",
    "autoskill",
    "enchantskill",
]
CAP = 100


def single(x):
    return c_float(x).value


def cast(value):
    # CLR conversion for out-of-range single precision values in the pinned oracle.
    return int(value) if -2147483648 <= value < 2147483648 else -2147483648


def level_values(points, discrete=False):
    # Auto and enchant round the slope toward zero before interpolation,
    # and extrapolate with the largest nonnegative slope observed.
    if not discrete:
        points = {k: single(v) for k, v in points.items()}
    keys = sorted(points)
    values = [0] * CAP
    slope = 0
    for index, key in enumerate(keys):
        base = points[key]
        if index + 1 < len(keys):
            stop = keys[index + 1]
            delta = (points[stop] - base) / (stop - key)
            delta = (
                int(delta)
                if discrete
                else single(single(points[stop] - base) / (stop - key))
            )
            slope = max(slope, delta) if discrete else delta
        else:
            stop = CAP + 1
            delta = slope
        for level in range(max(key, 1), min(stop, CAP + 1)):
            values[level - 1] = single(single(base) + single(delta * (level - key)))
    return values


def levels(points, discrete=False):
    # Keep fractions until the skill property is materialized as a signed int.
    return list(map(cast, level_values(points, discrete)))


def curve(value):
    points = {int(a): int(b) for a, b in re.findall(r"\{(\d+),(\d+)\}", value)}
    return levels(points, True) if points else [int(value)] * CAP


def attributes(root, definitions, discrete=False):
    result = {}
    for symbol in root.findall("Symbol"):
        name = symbol.attrib["Name"]
        if name not in definitions:
            continue
        fields = {}
        for child in symbol.findall("Value"):
            i = int(child.attrib["ID"])
            if 1 <= i <= 3:
                points = {
                    int(e.attrib["Level"]): int(e.attrib["Value"])
                    for e in child.findall("SkillLevelValue")
                }
                fields[str(i)] = [
                    int(child.attrib["Type"]) if discrete else 0,
                    min(points),
                    levels(points, discrete),
                ]
        result[str(definitions[name]["ID"])] = fields
    return result


def project(node, ints, text, flags):
    return {
        **{key: int(node.attrib[key]) for key in ints.split()},
        **{key: node.attrib[key] for key in text.split()},
        **{key: node.attrib[key].lower() == "true" for key in flags.split()},
    }


def active(node):
    result = project(
        node,
        "ID Type FactionID SubID CastEffectID StateEffectID AttackRadius CastActionID StartSkillID FinishSkillID VanishSkillID RequireLevel MaxSkillLevel WeaponLimit FixedAttackActionCount SkillCostType",
        "Name ShortDesc FullDesc IconBundleDir IconAtlasName Icon MaleCastSound FemaleCastSound TargetType",
        "IsArua IsPhysical HorseLimit IsSkillNoTarget IsSkillNoAddAttackSpeedCooldown",
    )
    result.update(
        RawPropertiesConfig=node.attrib["Properties"], ElementalSeries=0, AutoIndex=0
    )
    return result


def automatic(node):
    result = project(
        node,
        "ID Type CastSkillID ParentSkillID ActivateIfLostBuff ActivateWhenHPPercentDropBelow ActivateAfterDoTotalCritHit ActivateIfNoUseSkillForFrame ActivateIfNoUseSkillCauseLostInvisibilityForFrame ActivateEachFrame",
        "Name",
        "ActivateIfHitTarget ActivateWhenBeHit ActivateWhenDoCritHit ActivateAfterDie",
    )
    for key in ("CastPercent", "CastSkillLevel", "DelayPerCast", "MaxCastCount"):
        result[key + "ByLevel"] = curve(node.attrib[key])
    for key in ("ActivateWhenBeHitBySkills", "ActivateWhenHitWithSkills"):
        result[key] = [int(v) for v in node.attrib[key].split(",") if int(v) != -1]
    result["StackCount"] = 0
    return result


def catalog():
    names = symbols()["names"]
    tables, active_root, auto_root, enchant_root = (
        ET.fromstring(read("Client", f"Assets/config/{key}.xml")) for key in FILES[1:]
    )
    return {
        "cast": active_root.attrib["SkillCastSoundBundleDir"],
        "skills": {
            node.attrib["ID"]: active(node) for node in active_root.findall("Skill")
        },
        "curves": {
            node.attrib["Name"]: attributes(node, names)
            for node in tables.findall("Skill")
        },
        "auto": {
            node.attrib["ID"]: automatic(node)
            for node in auto_root.findall("AutoSkill")
        },
        "enchant": {
            node.attrib["ID"]: {
                "ID": int(node.attrib["ID"]),
                "Name": node.attrib["Name"],
                "related": {
                    entry.attrib["ID"]: attributes(entry, names, True)
                    for entry in node.findall("RelatedSkill")
                },
            }
            for node in enchant_root.findall("Skill")
        },
    }


def unpack(fields, level):
    result = {}
    for key, props in fields.items():
        values, types = [0, 0, 0], [0, 0, 0]
        for i, (kind, start, series) in props.items():
            if level >= start:
                values[int(i) - 1] = series[level - 1]
                types[int(i) - 1] = kind
        result[key] = [values, types]
    return result


def check_spells(path, book):
    import json

    samples = []
    for line in path.read_text().splitlines():
        case = json.loads(line)
        group = case["kind"]
        key = str(case["id"])
        row = book[group][key]
        level_key = str(int(key) % 100 + 1)
        if group == "enchant":
            assert row["Name"] == case["name"]
            for related, levels in case["related"].items():
                samples.append([group, key, level_key, related, levels[level_key]])
                for level, values in levels.items():
                    assert unpack(row["related"][related], int(level)) == values, (
                        key,
                        related,
                        level,
                    )
            continue
        expected = case["fields"]
        if group == "skills":
            samples.append([group, key, level_key, "", case["levels"][level_key]])
            fields = book["curves"].get(row["RawPropertiesConfig"], {})
            for level, values in case["levels"].items():
                assert unpack(fields, int(level)) == values, (key, level)
        else:
            for name in row:
                if name.endswith("ByLevel"):
                    expected[name] = [
                        expected[name].get(str(i), {}).get("Value", 0)
                        for i in range(1, 101)
                    ]
            samples.append(
                [
                    group,
                    key,
                    level_key,
                    "",
                    {
                        k[:-7]: v[int(level_key) - 1]
                        for k, v in expected.items()
                        if k.endswith("ByLevel")
                    },
                ]
            )
        assert row == expected, (
            key,
            [k for k in row if row[k] != expected.get(k)],
            set(expected) - set(row),
        )
    return samples


def check_loader(folder, book, visuals):
    """Compare the loaded dictionaries before the client projects them into properties."""
    import json

    loaded = json.loads((folder / "loaded.json").read_text())
    assert loaded["cast"] == book["cast"]
    assert loaded["effects"] == visuals["effects"]
    assert loaded["actions"] == visuals["actions"]
    assert loaded["clips"] == {str(row["ID"]): row for row in visuals["clips"]}
    assert loaded["sounds"] == visuals["cues"]["effects"]
    source = ET.parse(folder / "skillpropertieslua.xml")
    curves = loaded["curves"]
    assert curves.keys() == book["curves"].keys()
    checked = 0
    for node in source.findall("Skill"):
        name = node.attrib["Name"]
        for symbol in node.findall("Symbol"):
            key = symbol.attrib["Name"]
            for child in symbol.findall("Value"):
                index = child.attrib["ID"]
                points = {
                    int(e.attrib["Level"]): int(e.attrib["Value"])
                    for e in child.findall("SkillLevelValue")
                }
                values = level_values(points)
                rows = curves[name][key][index]
                assert len(rows) == CAP - min(points) + 1
                for level, value in rows:
                    assert values[level - 1] == single(value), (name, key, index, level)
                checked += len(rows)
    print("PASS skill loader, effect copies, impact sounds and raw level values", checked)
