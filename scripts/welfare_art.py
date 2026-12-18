"""Extract the six paired tab states in the configured prefab order."""
import re

from PIL import Image

from inputs import read
from recharge_art import sprites
from top_art import PREFABS


def build(out):
    root = PREFABS.rsplit("MainUI/", 1)[0]
    prefab = read("Client", root + "Welfare/UIWelfare.prefab").decode()
    headers = re.findall(r"TabHeaderNormalSprite: (\w+)\s+TabHeaderActiveSprite: (\w+)", prefab)
    if len(headers) != 6:
        raise ValueError("Unexpected welfare tab count")
    source = sprites("Welfare", {"Btn_Close"} | {name for pair in headers for name in pair})
    sheet = Image.new("RGBA", (1664, 154))
    for i, pair in enumerate(headers):
        for j, name in enumerate(pair):
            sheet.alpha_composite(source[name], (264 * i, 77 * j))
    sheet.alpha_composite(source["Btn_Close"].resize((72, 72), Image.Resampling.LANCZOS), (1584, 0))
    sheet.save(out / "welfare.png", optimize=True)
