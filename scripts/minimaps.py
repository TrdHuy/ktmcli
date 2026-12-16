"""Publish map previews as optional, content-addressed files."""

import hashlib
import json
import os
import xml.etree.ElementTree as ET
from importlib.metadata import version
from io import BytesIO
from pathlib import Path

from catalogs import maps
from inputs import read
from map_packs import DEST, blob, objects, pack

CACHE = Path("out/preview-cache")


def convert(oid):
    key = f"{oid}-{version('UnityPy')}-{version('Pillow')}.json"
    receipt = CACHE / key
    if receipt.is_file():
        entry = json.loads(receipt.read_bytes())
        path = DEST / (entry["sha256"]+".zip")
        if path.is_file() and hashlib.sha256(path.read_bytes()).hexdigest()==entry["sha256"]:
            return entry, False
    import UnityPy

    source = UnityPy.load(blob("ClientResources",oid))
    [sprite] = [o.read() for o in source.objects if o.type.name=="Sprite"]
    output = BytesIO()
    sprite.image.save(output,"PNG",compress_level=2)
    entry = pack([("preview.png", output.getvalue())])
    tmp = receipt.with_suffix(".tmp")
    tmp.write_text(json.dumps(entry))
    os.replace(tmp, receipt)
    return entry, True


def build():
    CACHE.mkdir(exist_ok=True,parents=True)
    DEST.mkdir(exist_ok=True,parents=True)
    assets = objects("ClientResources","Map")
    catalog = maps(ET.fromstring(read("Client","Assets/config/mapconfig.xml")))
    index = {}
    done = {}
    changed = 0
    for key, row in catalog.items():
        folder = row["ImageFolder"].lower()
        path = f"map/{folder.split('/')[-2]}/data/{folder}/minimap.unity3d"
        oid = assets[path]
        if oid not in done:
            done[oid], rebuilt = convert(oid)
            changed += rebuilt
        index[str(key)] = done[oid]
    tmp = DEST/"previews.tmp"
    tmp.write_text(json.dumps(index,separators=(",",":")))
    os.replace(tmp,DEST/"previews.json")
    print("PASS",len(index),"maps",len(done),"previews",changed,"rebuilt")


if __name__=="__main__":
    build()
