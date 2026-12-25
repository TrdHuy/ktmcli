"""Pack the private draw board and its animation strips into a single atlas."""
import UnityPy
from PIL import Image

from inputs import read
from recharge_art import sprites
from sprite_image import picture


def build(out):
    sheet = Image.new("RGBA", (2400, 1453))
    parts = {"background": (0, 0, 1434, 893), "btn_close": (1434, 580, 56, 56)}
    for index, state in enumerate(("active", "disble")):
        parts[f"btn_ruttham_{state}"] = (1434, 155 * index, 610, 155)
        parts[f"btn_lanhthuong_{state}"] = (1434, 310 + 135 * index, 267, 135)
    for index, name in enumerate("4321"):
        parts[name] = (1434 + index * 98, 636, 98, 98)
    for name, image in sprites("LuckyCircle", set(parts)).items():
        x, y, w, h = parts[name]
        sheet.paste(image.resize((w, h), Image.Resampling.LANCZOS), (x, y))

    source = read("ClientResources", "UI_0/Data/Resources/UI/MainGame/Animation.unity3d")
    groups = {"ItemBoxAnimation" + (str(i) if i else ""): {} for i in range(7)}
    for obj in UnityPy.load(source).objects:
        if obj.type.name == "Sprite":
            frame = obj.read()
            group = frame.m_RD.texture.read().m_Name
            if group in groups:
                groups[group][frame.m_Name] = frame
    for i, frames in enumerate(groups.values()):
        sequence = range(40, 100, 2) if i else range(24)
        for j, n in enumerate(sequence):
            frame = picture(frames[f"Comp 1_{n:05}"])
            sheet.paste(frame.resize((80, 80), Image.Resampling.LANCZOS), (80*j, 893+80*i))
    sheet.save(out / "lucky.webp", quality=85, method=4)
