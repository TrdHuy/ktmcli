"""Assemble the inventory frame and buttons from the pinned UI bundle."""
import re

from PIL import Image

from inputs import read
from recharge_art import sprites
from top_art import PREFABS


def build(out):
    path = PREFABS.rsplit("MainUI/", 1)[0] + "UIBag.prefab"
    prefab = read("Client", path).decode()
    names = set(re.findall(r"_SpriteName: (.+)", prefab))
    source = sprites("Bag", names)
    regions = {
        "Background_TuiDo": (0, 0, 972, 963),
        "Btn_SapXep": (0, 965, 201, 54),
        "btn_bayban_active": (203, 965, 201, 54),
        "Btn_Close": (406, 965, 57, 57),
        "Btn_ThemVangBac (2)": (465, 965, 54, 54),
    }
    sheet = Image.new("RGBA", (972, 1024))
    for name, (x, y, width, height) in regions.items():
        if source[name].size != (width, height):
            raise ValueError("Unexpected inventory sprite " + name)
        sheet.paste(source[name], (x, y))
    sheet.save(out / "bag_window.webp", lossless=True)
