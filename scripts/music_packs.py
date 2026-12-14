"""Deduplicate map soundtracks by pinned source blob outside the installation."""
import io
import json
import wave
import xml.etree.ElementTree as ET

import UnityPy
from catalogs import maps
from inputs import read
from map_packs import DEST, blob, objects, pack


def build():
    DEST.mkdir(exist_ok=True, parents=True)
    sources = objects("ClientResources", "Map")
    definitions = maps(ET.fromstring(read("Client", "Assets/config/mapconfig.xml")))
    converted, routes = {}, {}
    for key, row in definitions.items():
        path = row["MusicBundle"].lower()
        oid = sources["map/" + path.split("/")[-2] + "/data/" + path]
        if oid not in converted:
            bundle = UnityPy.load(blob("ClientResources", oid))
            [clip] = [item.read() for item in bundle.objects if item.type.name == "AudioClip"]
            assert clip.m_Name.lower() == "music"
            [raw] = clip.samples.values()
            with wave.open(io.BytesIO(raw)) as track:
                assert track.getsampwidth() == 2 and track.getnchannels() in (1, 2)
                assert abs(track.getnframes()/track.getframerate()-clip.m_Length) < 0.1
            converted[oid] = pack([("music.wav", raw)])
        routes[key] = converted[oid]
    index = DEST / "music.json"
    tmp = index.with_suffix(".tmp")
    tmp.write_text(json.dumps(routes, sort_keys=True, separators=(",", ":")))
    tmp.replace(index)
    print("PASS", len(routes), "maps", len(converted), "distinct music bundles")


if __name__ == "__main__":
    build()
