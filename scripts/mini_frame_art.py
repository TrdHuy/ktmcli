"""Extract the sprite regions used by the two compact HUD tabs."""

from PIL import Image
from recharge_art import sprites


def build(out):
    layout = {
        "background": (0, 0, 394, 313),
        "btn_NV": (394, 0, 70, 125),
        "btn_todoi": (464, 0, 70, 125),
        "btn_prev": (534, 0, 50, 50),
        "Nhiemvu_Avarta": (394, 125, 102, 102),
        "Nhiemvu_Key": (496, 125, 30, 38),
        "TickMark": (526, 125, 34, 31),
        "NhiemVu_Btn_ThongTinDoi": (394, 227, 200, 55),
        "Nhiemvu_Line": (0, 313, 391, 2),
        "Background_HP": (534, 50, 24, 22),
        "Background_TheLuc": (0, 315, 280, 30),
    }
    sheet = Image.new("RGBA", (594, 345))
    for key, image in sprites("MainUI", set(layout)).items():
        x, y, width, height = layout[key]
        if image.size != (width, height):
            raise ValueError(f"Unexpected sprite dimensions for {key}")
        sheet.alpha_composite(image, (x, y))
    sheet.save(out / "mini_frame.png", optimize=True)
