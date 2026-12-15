"""Build the private gear refinement panel from its original sprites."""
from PIL import Image

from recharge_art import sprites


def build(out):
    parts = {"background": (0, 0, 1501, 1022), "Btn_Close": (0, 1022, 60, 60),
             "btn_luyenhoa": (60, 1022, 312, 66), "Tick": (372, 1022, 57, 57),
             "Tick_Active": (429, 1022, 57, 57), "input_right": (486, 1022, 312, 57)}
    sheet = Image.new("RGBA", (1501, 1088))
    for name, image in sprites("EquipLevelUp", set(parts)).items():
        x, y, w, h = parts[name]
        sheet.paste(image.resize((w, h), Image.Resampling.LANCZOS), (x, y))
    sheet.save(out / "refine.webp", quality=87, method=4)
