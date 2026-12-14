"""Convert the item definitions used by the client and the two icon atlases."""
import re
import json
import xml.etree.ElementTree as ET
from inputs import read

SOURCE = "Assets/Scripts/FSPlay/KiemVu/Loader/Loader_Item.cs"
TEXT = "Name IconBundleDir IconAtlasName Icon MapSpriteBundleDir MapSpriteAtlasName View Intro".split()
NUMBERS = ("Category Genre DetailType ParticularType Level SuiteID BindType Series Price ItemValue "
           "MakeCost ResMale ResFemale ScriptID ZhenSkillID NearbyZhenSkill FightPower").split()


def files():
    source = read("Client", SOURCE).decode("utf-8-sig")
    entries = re.findall(r"^\s*Loader.LoadItemFromPath\(bundle, Consts\.(\w+)\);", source, re.M)
    assert len(entries)==33
    return ["Assets/config/items/"+name.lower().replace("_","/")+".xml" for name in entries]


def definitions():
    items = {}
    for path in files():
        for node in ET.fromstring(read("Client",path)):
            key = int(node.attrib["ItemID"])
            assert key not in items
            data = {"ItemID":key,**{name:node.get(name,"") for name in TEXT}}
            for name in NUMBERS:
                data[name]=int(node.get(name,0 if name=="Level" else -1))
            data["IsArtifact"]=node.get("IsArtifact","false").lower()=="true"
            data["IsEquip"]=1<=data["Genre"]<=4
            data["IsMedicine"]=data["Genre"]==17
            data["IsScriptItem"]=data["Genre"]==18 and data["ScriptID"]!=-1
            items[key]=data
    return items


def build(out):
    import UnityPy
    catalog = definitions()
    icons = {}
    for i in (1,2):
        bundle=f"Icon/EquipIcon{i}.unity3d"
        asset=UnityPy.load(read("ClientResources","UI_0/Data/Resources/UI/"+bundle))
        sprites=sorted((o.read() for o in asset.objects if o.type.name=="Sprite"),key=lambda s:s.m_Name)
        [sheet] = [o.read().image for o in asset.objects if o.type.name=="Texture2D"]
        for sprite in sprites:
            rect = sprite.m_RD.textureRect
            assert sprite.m_RD.settingsRaw==64
            rect = sprite.m_Rect
            x,y,w,h = (int(rect.x),sheet.height-int(rect.y+rect.height),int(rect.width),int(rect.height))
            assert 0<=x<x+w<=sheet.width and 0<=y<y+h<=sheet.height
            icons[bundle+"/"+sprite.m_Name]=[i,x,y,w,h]
        sheet.save(out/f"items{i}.png")
    missing=sum(row["IconBundleDir"]+"/"+row["Icon"] not in icons for row in catalog.values())
    print("Item totals",len(catalog),len(icons),missing,"unmatched",flush=True)
    for key,data in [("items",catalog),("icons",icons)]:
        (out/(key+".json")).write_text(json.dumps(data,ensure_ascii=False,separators=(",",":")))
