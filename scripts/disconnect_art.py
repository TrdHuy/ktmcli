"""Build the disconnect dialog from the pinned role session UI."""
import re

from PIL import Image

from inputs import read
from recharge_art import sprites
from top_art import PREFABS


def build(out):
    prefab = read("Client", PREFABS.rsplit("MainUI/", 1)[0] + "UIDisconnected.prefab").decode()
    cells = {
        "Background": (0, 0, 700, 466),
        "Btn_Ketnoilai": (0, 468, 230, 65),
        "Btn_Thoatgame": (232, 468, 230, 65),
    }
    names = set(re.findall(r"_AtlasName: Disconnect\s+_SpriteName: (\w+)", prefab))
    if names != cells.keys():
        raise ValueError("Unexpected disconnect dialog sprites")
    sheet = Image.new("RGBA", (700, 533))
    for name, image in sprites("Disconnect", names).items():
        x, y, width, height = cells[name]
        if image.size != (width, height):
            raise ValueError(f"Unexpected size for {name}")
        sheet.paste(image, (x, y))
    sheet.save(out / "disconnect.webp", lossless=True)
