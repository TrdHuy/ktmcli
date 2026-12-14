"""Verify the optional previews independently of screen dimensions."""
import hashlib
import json
import zipfile
from io import BytesIO

from PIL import Image
from map_packs import DEST, plan

previews = json.loads((DEST/"previews.json").read_bytes())
assert set(previews)=={str(key) for key, _, _ in plan()}
checked = set()
for row in previews.values():
    key = row["sha256"]
    assert row["url"]=="regions/"+key+".zip"
    if key in checked:
        continue
    data = (DEST/(key+".zip")).read_bytes()
    assert len(data)==row["size"] and hashlib.sha256(data).hexdigest()==key
    with zipfile.ZipFile(BytesIO(data)) as archive:
        assert archive.namelist()==["preview.png"]
        image = Image.open(BytesIO(archive.read("preview.png")))
        assert image.width>0 and image.height>0
        image.verify()
    checked.add(key)
print("PASS",len(previews),"maps",len(checked),"verified previews")
