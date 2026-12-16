"""Convert Unity XML to typed data for the local world pack."""
import xml.etree.ElementTree as ET

from config_paths import CATALOGS, xml_path
from inputs import SCENE, read

SOURCES = ("mapconfig", "worldmap", "colonymap", "crossservermap", "title",
           "animatedtitle/officetitle", "animatedtitle/mantletitle", "repute", "items/lifeskill")


def fields(node, numbers="", labels=""):
    result = {}
    for names, cast in [(numbers, int), (labels, str)]:
        for key in names.split():
            target, _, source = key.partition("=")
            result[target] = cast(node.attrib[source or target])
    return result


def maps(root):
    result = {}
    for node in root.findall("Map"):
        data = fields(node,
            "ID Width Height PartWidth PartHeight HorizontalCount VerticalCount Level=MapLevel",
            "Name Code=MapCode MusicBundle ImageFolder Obstruction Teleport=teleports Zone=zones "
            "NPCList=npcs MonsterList=Monsters GrowPointList=GrowPoints MapSetting=Setting MapType")
        data["ShowMiniMap"] = {"true": True, "false": False}[node.attrib["ShowMiniMap"].strip().lower()]
        result[data["ID"]] = data
    return result


def world(root):
    def part(node):
        data = fields(node, "", "ImageFileName")
        data["Places"] = [fields(p, "MapCode IconPosX IconPosY Type", "IconName") for p in node.findall("Place")]
        return data

    main = root.find("World")
    global_map = part(main)
    global_map["Areas"] = [fields(n, "ID PosX PosY", "Name") for n in main.findall("Area")]
    areas = []
    for node in root.findall("Area"):
        area = part(node)
        area["ID"] = int(node.attrib["ID"])
        area["WayPorts"] = [fields(p, "MapCode IconPosX IconPosY") for p in node.findall("WayPort")]
        areas.append(area)
    return {"WorldMap": global_map, "Areas": areas}


def titles(root, office):
    result = []
    for tag in root.findall("Rank" if office else "Title"):
        data = fields(tag, "ID EffectID" if office else "RoleValue", "BundleDir AtlasName")
        data.update({k: float(tag.attrib[k]) for k in ("AnimationSpeed", "Scale")})
        data["SpriteNames"] = [n.attrib["Name"] for n in tag.findall("Sprite")]
        result.append(data)
    return result


def repute(root):
    groups = []
    for camp in root.findall("camp"):
        data = fields(camp, "Id=id", "Name=name")
        data["Class"] = []
        for entry in camp.findall("class"):
            row = fields(entry, "Id=id DefaultLevel=default_level DailyLimit=daily_limit", "Name=name")
            row["Tips"] = entry.get("tips", "")
            row["Level"] = []
            for level in entry.findall("level"):
                values = fields(level, "Id=id LevelUp=level_up", "Name=name")
                values["RequireLevel"] = int(level.get("require_level", 0))
                row["Level"].append(values)
            data["Class"].append(row)
        groups.append(data)
    return {"Camp": groups}


def life(root):
    recipes = []
    for node in root.findall("TotalRecipe"):
        data = fields(node, "ID Category Kind Belong SkillLevel Cost ExpGain MakeTime")
        for tag, amount in (("ListProduceOut", "Rate"), ("ListStuffRequest", "Number")):
            data[tag] = [fields(n, amount+" ItemTemplateID") for n in node.findall(tag)]
        recipes.append(data)
    return {
        "TotalSkill": [fields(n, "Gene Belong", "Name") for n in root.findall("TotalSkill")],
        "TotalRecipeDesc": [fields(n, "KindId", "Name") for n in root.findall("TotalRecipeDesc")],
        "TotalRecipe": recipes,
        "TotalExp": [fields(n, "Level Exp") for n in root.findall("TotalExp")],
    }


def catalogs():
    region, atlas, colonies, cross, roles, offices, mantles, ranks, trades = (
        ET.fromstring(read("Client", xml_path(name))) for name in CATALOGS
    )
    return {
        "maps": maps(region),
        "atlas": world(atlas),
        "colonies": {int(n.attrib["MapID"]): fields(n, "MapID MapFightID PosX PosY Star", "Type")
                     for n in colonies.findall("Node")},
        "cross": {"Maps": [fields(n, "IconPosX IconPosY Type NPCMapCode NPCID", "MapName IconName")
                           for n in cross.findall("Map")]},
        "titles": {int(n.attrib["ID"]): fields(n, "ID Duration", "Text Description") for n in roles.findall("Title")},
        "offices": titles(offices, True),
        "mantles": titles(mantles, False),
        "ranks": repute(ranks),
        "trades": life(trades),
        "settings": settings(ET.fromstring(read("Extension", SCENE + "MapSetting.xml"))),
    }


def settings(root):
    data = {}
    for tag, numbers, switches in [
        ("RateConfig", "DropRate ExpRate MoneyRate", ""),
        ("Base", "PKAllSubStamina SitHealHP SitHealMP SitHealStamina", "IsCopyScene FreePK AllowPK AllowStall AllowTrade"),
        ("PK", "SubPKValueTick", "AllowChangePKStatus AllowFightTarget"),
        ("Challenge", "", "AllowChallenge"),
        ("Skill", "", "AllowUseSkill AllowUseOffensiveSkill"),
        ("Team", "", "AllowTeam AllowCreateTeam AllowInviteToTeam AllowKickFromTeam AllowLeaveTeam AllowJoinTeam AllowChangeTeamLeader"),
        ("Item", "", "AllowUseItem"),
        ("Revive", "", "AllowReviveAtPos AllowUseReviveMedicine"),
    ]:
        node = root.find(tag)
        data.update(fields(node, numbers))
        for name in switches.split():
            data[name] = {"true": True, "false": False}[node.attrib[name].strip().lower()]
    data["ForceChangePKStatusTo"] = int(root.find("PK").attrib["ForceChangePKStatusTo"] or -1)
    for tag, key in (("Skill", "BanSkills"), ("Item", "BanItems")):
        text = root.find(tag).attrib[key]
        data[key] = list(dict.fromkeys(map(int, text.split(";")))) if text else []
    return data


def reputation():
    result = []
    for group in ET.fromstring(read("Client", xml_path("XML_REPUTE"))).findall("camp"):
        classes = []
        for item in group.findall("class"):
            row = fields(item, "Id=id DefaultLevel=default_level DailyLimit=daily_limit", "Name=name")
            row["Tips"] = item.get("tips","")
            row["Level"] = [
                dict(fields(n,"Id=id LevelUp=level_up","Name=name"), RequireLevel=int(n.get("require_level",0)))
                for n in item.findall("level")
            ]
            classes.append(row)
        result.append(dict(fields(group,"Id=id","Name=name"), Class=classes))
    return result
