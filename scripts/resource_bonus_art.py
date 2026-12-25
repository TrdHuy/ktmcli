"""Pack the resource reward window and its 30-frame item effect."""

import re

from PIL import Image
import UnityPy

from inputs import read
from recharge_art import sprites
from top_art import PREFABS
from sprite_image import picture


def build(out):
    sheet = Image.new("RGBA", (910, 1668))
    layout = {
        "background": (0, 0, 843, 769),
        "btn_xacnhantai": (0, 769, 250, 75),
        "btn_desau": (250, 769, 250, 75),
        "btn_nhanqua": (500, 769, 250, 75),
        "Btn_Clóe": (843, 0, 64, 64),
        "btn_cricel_percent": (750, 769, 153, 149),
        "background_load": (0, 844, 682, 49),
        "background_load_active": (682, 844, 20, 41),
    }
    for key, image in sprites("FirstDownload", set(layout)).items():
        x, y, width, height = layout[key]
        if image.size != (width, height):
            raise ValueError(f"Unexpected sprite dimensions for {key}")
        sheet.alpha_composite(image, (x, y))
    root = PREFABS.rsplit("MainUI/", 1)[0]
    clip = read("Client", root + "Animation/ItemBox/UIItemBoxAnimation4.prefab").decode()
    names = re.findall(r"^  - (Comp 1_\d+)$", clip, re.M)
    if len(names) != 30 or "_Duration: 2" not in clip:
        raise ValueError("Unexpected resource award animation")
    pending = {name: (i % 6 * 150, 918 + i // 6 * 150) for i, name in enumerate(names)}
    bundle = UnityPy.load(read("ClientResources", "UI_0/Data/Resources/UI/MainGame/Animation.unity3d"))
    for asset in bundle.objects:
        if asset.type.name != "Sprite":
            continue
        sprite = asset.read()
        if sprite.m_Name not in pending or sprite.m_RD.texture.read().m_Name != "ItemBoxAnimation4":
            continue
        image = picture(sprite)
        if image.size != (150, 150):
            raise ValueError(f"Unexpected frame bounds for {sprite.m_Name}")
        sheet.alpha_composite(image, pending.pop(sprite.m_Name))
    if pending:
        raise ValueError(f"Missing {len(pending)} resource award frames")
    sheet.save(out / "resource_bonus.png", optimize=True)
