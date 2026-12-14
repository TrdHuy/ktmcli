"""Build equipment layers by source blob, with separate lookup tables per action."""
import argparse
import hashlib
import io
import json
import os
from importlib.metadata import version
from multiprocessing import Pool
from pathlib import Path

from inputs import git, RES
from map_packs import blob, pack, DEST

CACHE = Path("out/layer-cache")
FORMAT = f"v1-{version('UnityPy')}-{version('Pillow')}"
PART = {"HEAD":0, "HAIR":1, "BODY":5, "LEFTHAND":6, "RIGHTHAND":7,
        "WEPLEFT":8, "WEPRIGHT":9, "HORSEFONT":12, "HORSEMID":13, "HORSEBACK":14, "MANTLE":16}


def routes():
    import re
    from body_sets import layers
    from inputs import read
    from modifiers import source

    codes = {int(i):c for i,c in re.findall(r"\(byte\) (\d+), '(.)'",source("Loader/Loader"))}
    data = iter(read("Client","Assets/config/characteractionset/actionconfig.xml"))

    def word():
        return "".join(codes[next(data)] for _ in range(next(data)))

    actions = ("FightStand","NormalStand","Walk","Run","Wound","Die","NormalAttack",
               "CritAttack","Magic","Sit","Jump")
    catalog = {}
    for mode in ("normal","ride"):
        for _ in range(next(data)):
            key = word()
            row = {action:word() for action in actions}
            row["RunAttack"] = row["Run"]
            catalog.setdefault(key,{})[mode] = row
    if next(data,None) is not None:
        raise ValueError("Unexpected animation table suffix")
    return {"actions":catalog,"order":layers()}


def sources():
    for raw in git("ClientResources","ls-tree","-r",RES).decode().splitlines():
        meta, path = raw.split("\t")
        if not path.startswith("CharacterActionSet_") or not path.endswith(".unity3d"):
            continue
        folder, name = path.split("/Data/Resources/CharacterActionSet/")[1].rsplit("/",1)
        action, direction = name.removesuffix(".unity3d").rsplit("_",1)
        yield action, folder, int(direction), meta.split()[-1]


def write(path, doc):
    tmp = path.with_suffix(f".{os.getpid()}.tmp")
    tmp.write_text(json.dumps(doc,separators=(",",":"),sort_keys=True))
    tmp.replace(path)


def convert(oid):
    receipt = CACHE / f"{oid}-{FORMAT}.json"
    try:
        info = json.loads(receipt.read_bytes())
        if info is None:
            return oid, None
        data = (DEST / (info["sha256"]+".zip")).read_bytes()
        if len(data)==info["size"] and hashlib.sha256(data).hexdigest()==info["sha256"]:
            return oid, info
    except (OSError,ValueError,KeyError,TypeError):
        pass
    import UnityPy
    from PIL import Image

    sprites = []
    for entry in UnityPy.load(blob("ClientResources",oid)).objects:
        if entry.type.name=="Sprite":
            sprite = entry.read()
            label, number = sprite.m_Name.rsplit("_",1)
            sprites.append((int(number),PART[label],sprite))
    sprites.sort(key=lambda row:row[:2])
    info = None
    if sprites:
        poses = []
        width = max(round(s.m_Rect.width) for _,_,s in sprites)+2
        height = max(round(s.m_Rect.height) for _,_,s in sprites)+2
        columns = min(len(sprites),max(1,2048//width))
        atlas = Image.new("RGBA",(columns*width,((len(sprites)+columns-1)//columns)*height))
        for i,(frame,part,sprite) in enumerate(sprites):
            image = sprite.image.convert("RGBA")
            x,y = (i%columns)*width+1,(i//columns)*height+1
            atlas.paste(image,(x,y))
            pivot = sprite.m_Pivot
            poses.append([frame,part,x,y,*image.size,round(-pivot.x*image.width)-160,
                          140-round((1-pivot.y)*image.height)])
        stream = io.BytesIO()
        atlas.save(stream,"PNG",compress_level=2)
        info = pack([("clip.png",stream.getvalue()),("parts.json",json.dumps(poses).encode())])
    write(receipt,info)
    return oid, info


def build(actions,workers):
    CACHE.mkdir(parents=True,exist_ok=True)
    DEST.mkdir(parents=True,exist_ok=True)
    write(DEST / "layers.json",routes())
    by_action = {}
    for action,folder,direction,oid in sources():
        by_action.setdefault(action,{}).setdefault(folder,{})[direction] = oid
    selected = actions or sorted(by_action)
    missing = set(selected)-set(by_action)
    if missing:
        raise ValueError(sorted(missing))
    with Pool(workers,maxtasksperchild=60) as pool:
        for action in selected:
            table = by_action[action]
            ids = {oid for row in table.values() for oid in row.values()}
            results = dict(pool.imap_unordered(convert,sorted(ids),chunksize=6))
            index = {folder:{k:results[v] for k,v in row.items()} for folder,row in table.items()}
            write(DEST / ("layers-"+action+".json"),index)
            print(action,len(ids),sum(v is None for v in results.values()),flush=True)


if __name__=="__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("actions",nargs="*")
    parser.add_argument("--workers",type=int,default=3)
    args = parser.parse_args()
    build(args.actions,args.workers)
