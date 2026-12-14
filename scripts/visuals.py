"""Typed sprite, character and effect metadata. Artwork stays in external packs."""
import xml.etree.ElementTree as ET

from catalogs import fields
from inputs import read

FILES = ("roleavarta","faction","stateeffect","element","activity/playerpray",
         "activity/ktseashellcircle","monsteractionset","bulletconfig","bulletactionset")


def indexed(entries):
    return {entry["ID"]: entry for entry in entries}


def boolean(text):
    return {"true": True, "false": False}[text.strip().lower()]


def portraits(root):
    for n in root.findall("Avarta"):
        row = fields(n, "ID Sex", "Name BundleDir AtlasName SpriteName=Sprite")
        row["IsDefaultTake"] = boolean(n.attrib["IsDefaultTake"])
        yield row


def factions(root):
    for n in root.findall("Faction"):
        row = fields(n, "ID Elemental Gender", "Name")
        row["Subs"] = {}
        for sub in n.findall("Sub"):
            branch = fields(sub,"ID","Name")
            branch["SkillIDs"] = [int(s.attrib["ID"]) for s in sub.findall("Skill")]
            branch["IsPhysical"] = int(sub.attrib["IsPhysical"])==1
            row["Subs"][branch["ID"]] = branch
        yield row


def effects(root):
    for n in root.findall("StateEffect"):
        row = fields(n,"ID=Id Layer","PosType EffectBundle IconBundle IconName Description=Tip")
        row.update(Loop=int(n.attrib["Loop"])==1, IsBuff=int(n.attrib["Buff"])==1)
        yield row


def elements(root):
    row = fields(root,"","BundleDir AtlasName")
    names = ("Metal","Wood","Earth","Water","Fire")
    for key,entry in zip(names,root.findall("Element"),strict=True):
        row[key] = fields(entry,"ID","Name SmallImage NormalImage BigImage")
    return row


def prayers(root):
    for n in root.findall("Pray"):
        row = fields(n,"Repute","Result PrayWord PrayThing")
        for attr in ("Items","Buffs"):
            pairs = []
            for token in n.attrib[attr].split(";"):
                try:
                    first,second = token.split("_")[:2]
                    pairs.append({"Key":int(first),"Value":int(second)})
                except ValueError:
                    continue
            row[attr] = pairs
        yield row


def circle(root):
    row = fields(root,"MinTimeTick MaxTimeTick MinRound MaxRound RateToTreasure")
    row["TreasurePosition"] = list(map(int,root.attrib["TreasurePosition"].split(";")))
    row["Cells"] = []
    for n in root.findall("Cells/Cell"):
        cell = fields(n,"Type","Name")
        for key in ("StageValues","Position_1","Position_2","Position_3"):
            column = "ValuesByStage" if key=="StageValues" else key
            cell[column] = list(map(int,n.attrib[key].split(";")))
        row["Cells"].append(cell)
    row["ExchangeSeashells"] = [fields(n,"Stage=ID Value") for n in root.findall("ExchangeSeashell/Stage")]
    row["BetRates"] = fields(root.find("BetRate"),"Bet_2 Bet_10 Bet_50")
    row["TurnRateByStages"] = [
        fields(n,"Stage=ID RateToSameType RateToPosition_1 RateToPosition_2 RateToPosition_3")
        for n in root.findall("TurnRate/Stage")
    ]
    return row


def clips(root):
    for n in root.findall("Bullet"):
        row = fields(n,"ID MoveKind StartHeight ExplodeRadius DamageInterval LifeTime MoveSpeed ExplodeRadiusAddTimes","Name")
        for name in ("IsFollowTarget","LoopAnimation"):
            row[name] = int(n.attrib[name])==1
        yield row


def actions(root):
    rows = {}
    for n in root.findall("Bullet"):
        row = fields(n,"ResID=ID","Name BundleDir")
        for name in ("HasFlyAction","HasFadeOutAction","HasExplodeAction","Use16Dir","AutoRotate","UseTrailEffect"):
            row[name] = int(n.attrib[name])==1
        for name in ("TrailDuration","TrailPeriod"):
            row[name] = float(n.attrib[name])
        rows[row["ResID"]] = row
    return {"SoundBundleDir":root.find("Sound").attrib["BundleDir"],"ResDatas":rows}


def visuals():
    faces,schools,status,series,pray,wheel,monsters,config,animation = (
        ET.fromstring(read("Client","Assets/config/"+name+".xml")) for name in FILES
    )
    return {
        "portraits": indexed(portraits(faces)),
        "factions": indexed(factions(schools)),
        "effects": indexed(effects(status)),
        "elements": elements(series),
        "prayers": list(prayers(pray)),
        "circle": circle(wheel),
        "monsters": {"Monsters":indexed(dict(fields(n,"","ID BundleDir"),Use8Dir=boolean(n.attrib["Use8Dir"]))
                                        for n in monsters.findall("Set"))},
        "clips": list(clips(config)),
        "actions": actions(animation),
    }
