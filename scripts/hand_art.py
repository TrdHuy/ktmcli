"""Pack the hand assignment and quick chooser controls from pinned UI bundles."""

from PIL import Image
from recharge_art import sprites


def build(out):
    parts = {
        "SetHandSkill": {
            "background": (0, 0, 1273, 953),
            "Btn_TayDanh": (0, 953, 177, 178),
            "Btn_KyNang": (177, 953, 133, 134),
            "Btn_KyNang_Aura": (310, 953, 138, 140),
            "Btn_ThayDoiKyNang_Active": (448, 953, 110, 101),
            "btn_close": (558, 953, 90, 87),
        },
        "MainUI": {
            "bg_popup": (823, 953, 450, 380),
            "Btn_Close_Infor": (648, 953, 42, 50),
            "Line_Infor": (0, 1131, 498, 5),
        },
    }
    sheet = Image.new("RGBA", (1273, 1333))
    for bundle, layout in parts.items():
        for key, image in sprites(bundle, set(layout)).items():
            x, y, w, h = layout[key]
            if image.size != (w, h):
                raise ValueError(f"Unexpected {key} dimensions {image.size}")
            sheet.alpha_composite(image, (x, y))
    sheet.save(out / "hand_skill.png", optimize=True)
