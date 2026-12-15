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
    results = {}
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
        results[row["Result"]] = row
    return results.values()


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
        "cues": sounds(),
        "glow": enhancement(),
    }


def sounds():
    import re
    from modifiers import source
    codes = {int(i):ch for i,ch in re.findall(r"\(byte\) (\d+), '(.)'",source("Loader/Loader"))}
    def words(path):
        data = read("Client","Assets/config/"+path+"actionsetsound.xml")
        pos = 0
        while pos<len(data):
            length = data[pos]
            pos += 1
            if pos+length>len(data):
                raise ValueError("Incomplete clip name")
            yield "".join(codes[b] for b in data[pos:pos+length])
            pos += length
    def clip(value):
        return value.replace(".wav","").replace(".mp3","")
    voices = words("characteractionset/character")
    actors = words("monsteractionset/monster")
    missiles = words("skillactionset/bullet")
    result = {"voice":next(voices),"creature":next(actors),"male":{},"female":{},"actors":{},"effects":{}}
    for name in voices:
        for sex in ("male","female"):
            result[sex][name] = {"ActionName":name,"SoundName":clip(next(voices))}
    for name in actors:
        row = {"ResID":name}
        for field in "FightStand NormalStand Run Wound Die NormalAttack CritAttack".split():
            row[field] = next(actors)
        result["actors"][name] = row
    for code in missiles:
        row = {"ID":int(code)}
        for field in ("SoundFly","SoundFadeOut","SoundExplode"):
            row[field] = clip(next(missiles))
        result["effects"][int(code)] = row
    return result


def enhancement():
    import copy
    import struct
    def single(value):
        return struct.unpack("<f",struct.pack("<f",value))[0]
    xml = ET.fromstring(read("Client","Assets/config/weaponenhanceconfig.xml"))
    configs = {}
    for node in xml.findall("Weapon"):
        category = int(node.attrib["Category"])
        groups = {}
        for group in node.findall("Effect"):
            element = int(group.attrib["Series"])
            levels = {}
            for detail in group.findall("Detail"):
                row = fields(detail,"Level BodyGlowThreshold","BodyGlowColorFrom BodyGlowColorTo StarColor")
                for key in ("BodyAlpha","StarAlpha"):
                    row[key] = single(int(detail.attrib[key])/100)
                levels[row["Level"]] = row
            groups[element] = {"Series":element,"EffectsByLevel":levels}
        configs[category] = {"Category":category,"EffectsBySeries":groups}
    for node in xml.findall("ConfigDiv/WeaponDiv"):
        category = int(node.attrib["Category"])
        entry = copy.deepcopy(configs[-1])
        entry["Category"] = category
        for group in entry["EffectsBySeries"].values():
            for row in group["EffectsByLevel"].values():
                row["BodyGlowThreshold"] += int(node.attrib["BodyGlowThresholdAdd"])
                for key in ("BodyAlpha","StarAlpha"):
                    row[key] = single(row[key]+single(int(node.attrib[key+"Add"])/100))
        configs[category] = entry
    for entry in configs.values():
        for group in entry["EffectsBySeries"].values():
            for row in group["EffectsByLevel"].values():
                for key in ("BodyAlpha","StarAlpha"):
                    row[key] = round(row[key],6)
    return configs


def export_voice(out, cues):
    import io
    import wave
    import UnityPy
    source = read("ClientResources", "Sound_0/Data/"+cues["voice"])
    names = {r["SoundName"] for sex in ("male","female") for r in cues[sex].values()}-{""}
    exported = set()
    for obj in UnityPy.load(source).objects:
        if obj.type.name!="AudioClip":
            continue
        clip = obj.read()
        key = clip.m_Name
        if key not in names:
            continue
        assert key.isalnum() and key not in exported
        [pcm] = clip.samples.values()
        with wave.open(io.BytesIO(pcm)) as track:
            assert track.getsampwidth()==2 and 1<=track.getnchannels()<=2 and track.getnframes()>0
        (out/("voice-"+key+".wav")).write_bytes(pcm)
        exported.add(key)
    print("Character audio",len(exported),"missing",sorted(names-exported))
    assert names-exported=={"sb004"}
