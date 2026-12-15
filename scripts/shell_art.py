"""Pack the private seashell board at the design resolution of its prefab."""
from PIL import Image

from recharge_art import sprites


def build(out):
    atlas = Image.new("RGBA", (1734, 1300))
    parts = {"Background": (0, 0, 1734, 990), "Input_SoHienCo": (1356, 990, 312, 82),
             "Btn_Close": (1356, 1072, 64, 64), "4": (1244, 990, 112, 112),
             "star": (1420, 1072, 34, 32), "border": (0, 1245, 494, 41)}
    for i, suffix in enumerate(("_active", "")):
        parts["Btn_batdau" + suffix] = (i*314, 990, 314, 163)
        parts["Btn_Lanhthuong" + suffix] = (628, 990+i*108, 308, 108)
        parts["Btn_Lanhvoso" + suffix] = (936, 990+i*108, 308, 108)
        parts["Btn_soluong" + suffix] = (i*237, 1153, 237, 92)
    for name, image in sprites("SeashellCircle", set(parts)).items():
        x, y, w, h = parts[name]
        atlas.paste(image.resize((w, h), Image.Resampling.LANCZOS), (x, y))
    atlas.save(out / "shells.webp", quality=86, method=4)
