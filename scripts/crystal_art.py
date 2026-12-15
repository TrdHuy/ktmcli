"""Collect private synthesis, separation and refinement sprites in one atlas."""
from PIL import Image

from recharge_art import sprites


def build(out):
    sheet = Image.new("RGBA", (1501, 2114))
    groups = {
        "Enhance": {"Background": (0, 0, 1501, 1022), "Btn_Close": (0, 2044, 64, 64),
                    "btn_ghep": (64, 2044, 330, 70), "Btn_TachHuyenTinh_Active": (394, 2044, 320, 65),
                    "Tick": (714, 2044, 60, 60), "Tick_Active": (774, 2044, 60, 60)},
        "EquipRefineToFS": {"background": (0, 1022, 1501, 1022), "btn_close": (834, 2044, 60, 60),
                            "btn_xacnhan": (894, 2044, 312, 66)},
    }
    for bundle, parts in groups.items():
        for name, image in sprites(bundle, set(parts)).items():
            x, y, w, h = parts[name]
            sheet.paste(image.resize((w, h), Image.Resampling.LANCZOS), (x, y))
    sheet.save(out / "crystals.webp", quality=86, method=4)
