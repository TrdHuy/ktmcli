"""Publish the shared world and area artwork independently of the base pack."""
import json
import os
from io import BytesIO
import xml.etree.ElementTree as ET

import UnityPy
from inputs import read
from catalogs import world
from map_packs import DEST, pack
from sprite_image import picture, reject_blank


def build():
    DEST.mkdir(exist_ok=True,parents=True)
    catalog = world(ET.fromstring(read("Client","Assets/config/worldmap.xml")))
    assets = {}
    source = UnityPy.load(read("ClientResources","UI_0/Data/Resources/UI/MainGame/WorldMap.unity3d"))
    for entry in source.objects:
        if entry.type.name!="Sprite":
            continue
        sprite = entry.read()
        image = BytesIO()
        picture(sprite).save(image,"PNG",compress_level=3)
        assets[sprite.m_Name] = image.getvalue()
    cross = UnityPy.load(read("ClientResources","UI_0/Data/Resources/UI/MainGame/CrossServerMap.unity3d"))
    [background] = [o.read() for o in cross.objects if o.type.name=="Sprite" and o.read().m_Name=="CrossServerMap"]
    image = BytesIO()
    picture(background).save(image,"PNG",compress_level=3)
    assets["CrossServerMap"] = image.getvalue()
    colony = UnityPy.load(read("ClientResources","UI_0/Data/Resources/UI/MainGame/ColonyMap.unity3d"))
    for obj in colony.objects:
        if obj.type.name=="Sprite":
            sprite = obj.read()
            image = BytesIO()
            picture(sprite).save(image,"PNG",compress_level=3)
            assets["colony-"+sprite.m_Name] = image.getvalue()
    pages = [catalog["WorldMap"],*catalog["Areas"]]
    assert all(page["ImageFileName"] in assets for page in pages)
    icons = {place["IconName"] for page in pages for place in page["Places"]}
    print("Missing icons",sorted(icons-assets.keys()))
    reject_blank({name+".png":data for name,data in assets.items()})
    receipt = pack([(name+".png",assets[name]) for name in sorted(assets)])
    tmp = DEST/"atlas.tmp"
    tmp.write_text(json.dumps(receipt))
    os.replace(tmp,DEST/"atlas.json")
    print("PASS",len(pages),"pages",sum(len(p["Places"]) for p in pages),"places",len(assets),"sprites",receipt["size"],"bytes")


if __name__=="__main__":
    build()
