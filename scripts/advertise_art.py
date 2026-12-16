"""Pack the item-sharing dialog from the pinned UI bundles."""
import re

from PIL import Image

from inputs import read
from recharge_art import sprites
from top_art import PREFABS


def build(out):
    path = PREFABS.rsplit("MainUI/", 1)[0] + "UIAdvertiseItem.prefab"
    prefab = read("Client", path).decode()
    sources = {}
    for bundle, name in re.findall(r"_AtlasName: (\w+)\s+_SpriteName: (\w+)", prefab):
        sources.setdefault(bundle, set()).add(name)
    art = {}
    for bundle, names in sources.items():
        art.update(sprites(bundle, names))
    regions = {
        "Background_Infor": (0, 0, 477, 578),
        "Btn_Close_Infor": (480, 0, 45, 51),
        "Nhiemvu_Line": (0, 580, 300, 2),
        "Btn_Left_Active": (0, 584, 200, 70),
        "Btn_Gui": (202, 584, 200, 70),
        "Background_bg_thongtin": (404, 584, 100, 70),
    }
    atlas = Image.new("RGBA", (526, 654))
    for name, (x, y, width, height) in regions.items():
        atlas.paste(art[name].resize((width, height), Image.Resampling.LANCZOS), (x, y))
    atlas.save(out / "advertise.webp", lossless=True)
