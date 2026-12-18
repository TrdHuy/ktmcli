"""Prepare the animation and position metadata for status effects."""
from multiprocessing import Pool

from field_actors import CACHE, convert
from layer_packs import write
from map_packs import DEST, objects
from visuals import visuals


def build():
    CACHE.mkdir(parents=True,exist_ok=True)
    DEST.mkdir(parents=True,exist_ok=True)
    tree = objects("ClientResources","Effect_0")
    data = visuals()["effects"]
    paths = {key:"effect_0/data/"+row["EffectBundle"].lower() for key,row in data.items() if row["EffectBundle"]}
    with Pool(2) as pool:
        clips = dict(pool.imap_unordered(convert,sorted({tree[p] for p in paths.values() if p in tree})))
    index = {}
    for key,path in paths.items():
        item = clips.get(tree.get(path))
        if item:
            index[key] = {field:data[key][field] for field in ("PosType","Loop","Layer")}
            index[key]["item"] = item
    write(DEST/"auras.json",index)
    print("Definitions",len(data),"assigned",len(paths),"published",len(index))


if __name__=="__main__":
    build()
