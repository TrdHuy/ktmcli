"""Convert the pinned prize panel into private pack assets."""

from io import BytesIO
import re

from PIL import Image

from inputs import read
from recharge_art import sprites


def guide():
    prefab = read("Client", "Assets/Resources/KiemVu/Prefabs/UINew/MainGame/UIYouLong.prefab").decode()
    labels = re.findall(r'^  m_text: "((?:[^"\\]|\\.)*)"$', prefab, re.M)
    [text] = [value for value in labels if "<u>" in value]
    text = re.sub(r"\n +", " ", text)
    text = re.sub(r"\\(?:u([0-9a-fA-F]{4})|x([0-9a-fA-F]{2}))",
                  lambda m: chr(int(m[1] or m[2], 16)), text)
    return text.replace(r"\r\n", "\n")


def build(out):
    rects = {"Background": (0, 0, 1569, 1022), "Btn_Close": (1110, 1024, 63, 63)}
    for i, action in enumerate(("nhanthuong", "doitien", "doikhoi", "thulai", "tieptuc")):
        rects["btn_" + action] = (222*i, 1024, 217, 69)
    sheet = Image.new("RGBA", (1570, 1094))
    for key, image in sprites("YouLong", set(rects)).items():
        x, y, w, h = rects[key]
        if image.size != (w, h):
            raise ValueError(f"Unexpected round panel sprite dimensions for {key}")
        sheet.alpha_composite(image, (x, y))
    for quality in (92, 86, 80, 74, 68):
        encoded = BytesIO()
        sheet.save(encoded, format="WEBP", quality=quality, method=5)
        if encoded.tell() < 450_000:
            (out / "rounds.webp").write_bytes(encoded.getvalue())
            return
    raise ValueError("Round panel sheet exceeds world pack budget")
