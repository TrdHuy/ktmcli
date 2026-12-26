"""Pack the private prayer wheel and result panel from the pinned UI bundle."""

from io import BytesIO

from PIL import Image
from recharge_art import sprites


def build(out):
    regions = {
        "Background": (0, 0, 1529, 1017),
        "Background_VongQuay": (0, 1020, 642, 642),
        "Icon_Kim": (646, 1230, 36, 284),
        "Left_Title": (688, 1230, 501, 52),
        "Right_Title": (688, 1286, 470, 60),
        "Btn_ChucPhuc_Active": (688, 1350, 225, 65),
        "Btn_Nhan_Active": (918, 1350, 225, 65),
        "Btn_Close": (1148, 1350, 64, 64),
    }
    for i, (name, height) in enumerate(zip(("Kim", "Moc", "Thuy", "Hoa", "Tho"), (202, 200, 200, 204, 204))):
        regions["Active_" + name] = (646 + i * 172, 1020, 167, height)
    sheet = Image.new("RGBA", (1530, 1662))
    for key, image in sprites("PlayerPray", set(regions)).items():
        x, y, w, h = regions[key]
        if image.size != (w, h):
            raise ValueError(f"Unexpected prayer sprite dimensions for {key}")
        sheet.alpha_composite(image, (x, y))
    for quality in (90, 84, 78, 72, 66):
        encoded = BytesIO()
        sheet.save(encoded, format="WEBP", quality=quality, method=5)
        if encoded.tell() < 216_000:
            (out / "prayer.webp").write_bytes(encoded.getvalue())
            return
    raise ValueError("Prayer sheet exceeds world pack budget")
