"""Assemble the monthly rewards panel and its claimable-item loop."""
import re

from PIL import Image
import UnityPy

from inputs import read
from recharge_art import sprites
from top_art import PREFABS
from sprite_image import picture


def build(out):
    root = PREFABS.rsplit("MainUI/", 1)[0]
    prefab = read("Client", root + "Animation/ItemBox/UIItemBoxAnimation1.prefab").decode()
    names = re.findall(r"^  - (Comp 1_\d+)$", prefab, re.M)
    if len(names) != 30 or "_Duration: 2" not in prefab:
        raise ValueError("Unexpected monthly item animation")
    sheet = Image.new("RGBA", (1024, 744))
    positions = {"banner": (0, 0), "background_bottom": (0, 200), "trangthai_2": (0, 312),
                 "Icon_TheThuong": (136, 312), "btn_nhan": (228, 312), "btn_muangay": (372, 312)}
    images = sprites("Welfare", set(positions)) | sprites("Bag", {"Icon_GoldKhoa"})
    positions["Icon_GoldKhoa"] = (570, 312)
    for key, pos in positions.items():
        sheet.alpha_composite(images[key], pos)
    src = UnityPy.load(read("ClientResources", "UI_0/Data/Resources/UI/MainGame/Animation.unity3d"))
    frames = {}
    for entry in src.objects:
        if entry.type.name != "Sprite":
            continue
        sprite = entry.read()
        if sprite.m_Name in names and sprite.m_RD.texture.read().m_Name == "ItemBoxAnimation1":
            frames[sprite.m_Name] = picture(sprite)
    for i, name in enumerate(names):
        tile = frames[name].resize((102, 102), Image.Resampling.LANCZOS)
        sheet.alpha_composite(tile, (i % 10 * 102, 432 + i // 10 * 102))
    sheet.save(out / "monthly.png", optimize=True)
