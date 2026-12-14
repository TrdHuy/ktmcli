"""Check the published manifest against pinned inputs and every pose inside each package."""
import hashlib
import json
import sys
from io import BytesIO
from zipfile import ZipFile

from PIL import Image
from layer_packs import PART, DEST, sources


def check(selected):
    data = json.loads((DEST / "layers.json").read_bytes())
    assert len(data["actions"])==46
    assert data["actions"]["kongshou"]["normal"]["NormalStand"]=="FreeNormalStand"
    for table in data["actions"].values():
        for mode in table.values():
            assert mode["RunAttack"]==mode["Run"]
    assert all(set(data["order"][sex]["DEFAULT"]["Dirs"])==set(map(str,range(16))) for sex in ("Male","Female"))
    by_action = {}
    for action,folder,direction,oid in sources():
        if not selected or action in selected:
            group = by_action.setdefault(action, {})
            slot = (folder,str(direction))
            assert slot not in group, slot
            group[slot] = oid
    if selected:
        assert set(selected)==set(by_action)
    seen = set()
    total = 0
    empty = 0
    for action,group in by_action.items():
        index = json.loads((DEST / ("layers-"+action+".json")).read_bytes())
        assert set(group)=={(folder,d) for folder in index for d in index[folder]}
        for folder,d in group:
            total += 1
            doc = index[folder][d]
            if doc is None:
                empty += 1
                continue
            digest = doc["sha256"]
            assert doc["url"]=="regions/"+digest+".zip"
            if digest in seen:
                continue
            data = (DEST / (digest+".zip")).read_bytes()
            assert len(data)==doc["size"] and hashlib.sha256(data).hexdigest()==digest
            with ZipFile(BytesIO(data)) as pack:
                atlas = Image.open(BytesIO(pack.read("clip.png")))
                w,h = atlas.size
                atlas.verify()
                rows = json.loads(pack.read("parts.json"))
                assert rows and len({tuple(row[:2]) for row in rows})==len(rows), (action,folder,d)
                for frame,layer,x,y,width,height,dx,dy in rows:
                    assert frame>=0 and layer in PART.values()
                    assert x>=0 and y>=0 and width>0 and height>0 and x+width<=w and y+height<=h
            seen.add(digest)
    print("PASS",len(by_action),"actions",total,"bundles",len(seen),"unique packages",empty,"empty")


if __name__=="__main__":
    check(sys.argv[1:])
