"""Extract audio by resource and phase, outside the APK."""
import json
import string
import xml.etree.ElementTree as ET

import UnityPy
from inputs import read
from map_packs import DEST, pack

KEYS = string.digits + string.ascii_lowercase + "_" + string.ascii_uppercase + "./"
ACTIONS = ("fightstand","normalstand1","normalrun","wound","die","attack1","attack2")


def decode(data):
    pos = 0

    def name():
        nonlocal pos
        size = data[pos]
        pos += 1
        end = pos + size
        if end > len(data):
            raise ValueError("Incomplete sound identifier")
        text = "".join(KEYS[k] for k in data[pos:end])
        pos = end
        return text

    bundle = name()
    rows = {}
    while pos < len(data):
        key = name()
        rows[key] = {phase: sound for phase in ACTIONS if (sound := name())}
    return bundle, rows


def assignments():
    path, rows = decode(read("Client","Assets/config/monsteractionset/monsteractionsetsound.xml"))
    actors = {}
    for key, selector in (("monster","Monster"), ("npc","NPCs/NPC")):
        source = ET.fromstring(read("Client", f"Assets/config/{key}.xml"))
        for row in source.findall(selector):
            actors[row.attrib["ID"]] = rows.get(row.attrib["ResName"], {})
    return path, actors


def sounds(path):
    DEST.mkdir(parents=True,exist_ok=True)
    clips = {}
    for obj in UnityPy.load(read("ClientResources","Sound_0/Data/"+path)).objects:
        if obj.type.name!="AudioClip":
            continue
        [sample] = obj.read().samples.items()
        name,raw = sample
        assert raw[:4]==b"RIFF" and raw[8:12]==b"WAVE" and name not in clips
        clips[name] = pack([("cue.wav",raw)])
    return clips


def build():
    path, actors = assignments()
    clips = sounds(path)
    missing = {sound for row in actors.values() for sound in row.values()} - set(clips)
    assert not missing, missing
    index = DEST / "voices.json"
    tmp = index.with_suffix(".tmp")
    tmp.write_text(json.dumps({"actors":actors,"clips":clips},separators=(",",":")))
    tmp.replace(index)
    print("PASS",len(actors),"definitions",len(clips),"sounds",index.stat().st_size,"bytes")


if __name__=="__main__":
    build()
