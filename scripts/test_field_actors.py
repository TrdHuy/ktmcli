"""Check published directions, atlas bounds and transport integrity."""
import hashlib
import json
import zipfile
from io import BytesIO
from PIL import Image
from field_actors import DEST, sources

keys, groups = sources()
published = json.loads((DEST / "units.json").read_bytes())
assert keys == published["keys"]
assert groups.keys() == published["clips"].keys()
checked = {}
for name, directions in groups.items():
    clips = published["clips"][name]
    assert len(clips) == len(directions) in (1, 8)
    for oid, item in zip(directions, clips):
        if not oid:
            assert item is None
            continue
        if oid in checked:
            assert checked[oid] == item
            continue
        path = DEST / (item["sha256"] + ".zip")
        assert hashlib.sha256(path.read_bytes()).hexdigest() == item["sha256"]
        with zipfile.ZipFile(path) as archive:
            image = Image.open(BytesIO(archive.read("clip.png")))
            image.verify()
            poses = json.loads(archive.read("poses.json"))
            assert poses
            for x, y, w, h, dx, dy in poses:
                assert 0 <= x < x + w <= image.width
                assert 0 <= y < y + h <= image.height
        checked[oid] = item
assert published["clips"][keys["portal"]][0]
print("PASS", len(checked), "idle clips")
