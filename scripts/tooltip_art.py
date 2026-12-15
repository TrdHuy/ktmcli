"""Pack the tooltip action strip and native item backing for the private UI."""
from PIL import Image
from recharge_art import sprites


def build(out):
    sheet = Image.new("RGBA", (516, 770))
    parts = {"day (2)": (0, 0, 14, 759), "vong": (16, 0, 65, 171),
             "Btn_Active": (84, 0, 95, 152), "Btn_Close_Infor": (182, 0, 42, 50),
             "Line_Infor": (16, 300, 498, 5)}
    for key, image in sprites("MainUI", set(parts)).items():
        x, y, w, h = parts[key]
        if image.size != (w, h):
            raise ValueError(f"Unexpected tooltip sprite dimensions for {key}")
        sheet.alpha_composite(image, (x, y))
    backing = sprites("ItemBox", {"Left_Item"})["Left_Item"]
    sheet.alpha_composite(backing.resize((120, 120), Image.Resampling.LANCZOS), (16, 174))
    sheet.save(out / "tooltip.webp", format="WEBP", lossless=True, method=5)
