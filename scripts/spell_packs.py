"""Pack skill animation phases by content ID, keeping assets outside the APK."""
from multiprocessing import Pool

from field_actors import CACHE, convert
from layer_packs import write
from map_packs import DEST, objects
from visuals import visuals


def routes(action):
    folder = action["BundleDir"].lower()
    for phase, code in (("Fly",2),("FadeOut",3),("Explode",4)):
        if not action[f"Has{phase}Action"]:
            continue
        count = 16 if code!=4 and action["Use16Dir"] else 1
        for index in range(count):
            suffix = f"_{index}" if count==16 else ""
            yield phase, index, f"{folder}/animfile{code}{suffix}.unity3d"


def build():
    DEST.mkdir(parents=True,exist_ok=True)
    CACHE.mkdir(parents=True,exist_ok=True)
    tree = {}
    for group in ("Skill_0","Skill_1"):
        for path, oid in objects("ClientResources",group).items():
            key = path.split("/data/",1)[-1]
            if tree.setdefault(key,oid)!=oid:
                raise ValueError(f"Conflicting animation {key}")
    data = visuals()
    actions = data["actions"]["ResDatas"]
    clips = {row["ID"]:row for row in data["clips"]}
    needs = {path for action in actions.values() for _,_,path in routes(action)}
    with Pool(2) as pool:
        blocks = dict(pool.imap_unordered(convert,sorted({tree[p] for p in needs if p in tree})))
    table = {}
    for key, action in actions.items():
        config = clips.get(key,{})
        row = {field:action[field] for field in ("AutoRotate","UseTrailEffect","TrailDuration","TrailPeriod")}
        row.update({field:config.get(field,0) for field in ("StartHeight","LifeTime","MoveKind")})
        for phase, index, path in routes(action):
            frames = row.setdefault(phase,[])
            assert index==len(frames)
            frames.append(blocks.get(tree.get(path)))
        table[key] = row
    write(DEST/"spells.json",table)
    print("spells",len(table),"paths",len(needs),"missing",len(needs-tree.keys()),
          "blocks",len(blocks),"empty",sum(not b for b in blocks.values()))


if __name__=="__main__":
    build()
