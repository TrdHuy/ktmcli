"""Pack the system menu using the pinned prefab's atlas and direct quit sprite."""
from io import BytesIO
import re

from PIL import Image

from inputs import read
from recharge_art import sprites
from top_art import PREFABS


def build(out):
    path = PREFABS.rsplit("MainUI/", 1)[0] + "UISystemSetting.prefab"
    prefab = read("Client", path).decode()
    regions = {
        "Background": (0, 0, 1588, 999),
        "Btn_Music": (0, 1000, 912, 32),
        "Btn_Music_Active": (0, 1034, 49, 24),
        "Btn_Circle": (60, 1034, 45, 45),
        "Line": (110, 1034, 49, 4),
        "Icon_Hotro_1": (165, 1034, 25, 25),
        "Icon_Music": (200, 1034, 42, 45),
        "Icon_Speak": (250, 1034, 48, 39),
        "Btn_LuuThiepLap": (920, 1000, 250, 70),
        "Btn_Close": (1180, 1000, 64, 64),
        "Icon_Tick": (1250, 1000, 70, 70),
        "Icon_Tick_Active": (1330, 1000, 70, 70),
    }
    names = set(re.findall(r"_(?:SpriteName|ActiveSprite): (.+)", prefab))
    if regions.keys() != names:
        raise ValueError("Unexpected system menu sprites")
    images = sprites("SystemSetting", names)
    atlas = Image.new("RGBA", (1588, 1080))
    for name, (x, y, width, height) in regions.items():
        atlas.paste(images[name].resize((width, height), Image.Resampling.LANCZOS), (x, y))
    path = "Assets/Resources/KiemVu/Effects/Peach.png"
    meta = read("Client", path + ".meta").decode()
    guid = re.search(r"guid: (\w+)", meta)[1]
    sprite = re.search(r"213: (-?\d+)\s+second: 1\s", meta)[1]
    if f"m_Sprite: {{fileID: {sprite}, guid: {guid}," not in prefab:
        raise ValueError("Unexpected exit sprite")
    x, y, w, h = map(int, re.search(r"name: 1\s+rect:\s+serializedVersion: \d+\s+x: (\d+)\s+y: (\d+)\s+width: (\d+)\s+height: (\d+)", meta).groups())
    sheet = Image.open(BytesIO(read("Client", path))).convert("RGBA")
    atlas.paste(sheet.crop((x, sheet.height - y - h, x + w, sheet.height - y)), (1410, 1000))
    atlas.save(out / "system_menu.webp", lossless=True)
