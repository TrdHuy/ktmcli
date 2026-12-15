"""Pack enhancement controls and the shared one-second success animation."""
from PIL import Image

from recharge_art import sprites


def build(out):
    sheet = Image.new("RGBA", (1589, 1601))
    groups = {
        "SignetEnhance": {"Background": (0, 0, 1589, 1081), "Btn_Close": (0, 1081, 64, 64),
                          "Btn_CuongHoa": (64, 1081, 330, 70), "Tick": (394, 1081, 60, 60),
                          "Tick_Active": (454, 1081, 60, 60), "Icon": (844, 1081, 23, 23)},
        "Enhance": {"Btn_CuongHoa": (514, 1081, 330, 70), "Icon": (867, 1081, 23, 23)},
    }
    for bundle, parts in groups.items():
        for name, image in sprites(bundle, set(parts)).items():
            x, y, w, h = parts[name]
            sheet.paste(image.resize((w, h), Image.Resampling.LANCZOS), (x, y))
    frames = sprites("EquipEnhanceEffect", {f"{i:04}" for i in range(30)})
    for i in range(30):
        frame = frames[f"{i:04}"]
        w, h = frame.size
        canvas = Image.new("RGBA", (256, 256))
        canvas.paste(frame, ((256-w)//2, (256-h)//2))
        sheet.paste(canvas.resize((150, 150), Image.Resampling.LANCZOS), (150*(i%10), 1151+150*(i//10)))
    sheet.save(out / "enhance.webp", quality=86, method=4)
