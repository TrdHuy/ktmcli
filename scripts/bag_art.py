"""Build the item slot backdrop, four enhancement loops and consumable animation."""
from PIL import Image
import UnityPy

from inputs import read
from sprite_image import picture


def build(out):
    atlas = Image.new("RGBA", (15 * 80, 6 * 80))
    for bundle, names in (
        ("ItemBox", [["Left_Item", "Item_Khoa2"]] +
         [[f"{group}-{index}" for index in range(1, 11)] for group in range(951, 955)]),
        ("MainUI", [[f"791-{index}" for index in range(1, 16)]]),
    ):
        source = UnityPy.load(read("ClientResources", f"UI_0/Data/Resources/UI/MainGame/{bundle}.unity3d"))
        sprites = {s.m_Name: s for s in (obj.read() for obj in source.objects if obj.type.name == "Sprite")}
        for row, frames in enumerate(names, start=5 if bundle == "MainUI" else 0):
            for column, name in enumerate(frames):
                sprite = picture(sprites[name])
                atlas.paste(sprite.resize((80, 80), Image.Resampling.LANCZOS), (column * 80, row * 80))
    atlas.save(out / "bag_effects.png", optimize=True)
