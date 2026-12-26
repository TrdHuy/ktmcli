"""Build the private recharge sheet from pinned prefab transforms and sprites."""
import re

from PIL import Image
import UnityPy

from inputs import read
from top_art import PREFABS
from sprite_image import picture

BUTTONS = ("First Recharge", "Everyday Recharge", "Total Recharge", "Total Consume")
CELL = (256, 660)


def sprites(bundle, names):
    src = read("ClientResources", f"UI_0/Data/Resources/UI/MainGame/{bundle}.unity3d")
    images = {}
    for entry in UnityPy.load(src).objects:
        if entry.type.name == "Sprite":
            sprite = entry.read()
            if sprite.m_Name in names:
                images[sprite.m_Name] = picture(sprite)
    if names - images.keys():
        raise ValueError(f"Missing {bundle} sprites: {names - images.keys()}")
    return images


def build(out):
    root = PREFABS.rsplit("MainUI/", 1)[0]
    text = read("Client", root + "Welfare/UIWelfare.prefab").decode()
    objects = {key: obj for key, obj in re.findall(r"^--- !u!\d+ &(\d+)\n(.*?)(?=^--- !u!|\Z)", text, re.M | re.S)}
    names = {"background_right", "Background_Nap", "input", "Btn_Xem", "Btn_Thu", "banner_napthe", "Btn_Nhan", "trangthai_2"}
    names.update(re.findall(r"_SpriteName: ((?:text|icon)_(?:nap|tich)\w+)", text))
    images = sprites("Welfare", names) | sprites("Bag", {"Icon_Gold"})
    sheet = Image.new("RGBA", (1024, 1000))

    def paint(obj, parent, origin):
        components = [objects[key] for key in re.findall(r"component: {fileID: (\d+)", obj)]
        transform = components[0]

        def xy(prop):
            match = re.search(r"m_" + prop + r": {x: (.*?), y: (.*?)}", transform)
            return tuple(map(float, match.groups()))

        size = xy("SizeDelta")
        if parent:
            ax, ay = xy("AnchorMin")
            dx, dy = xy("AnchoredPosition")
            px, py = xy("Pivot")
            x = parent[0] + parent[2] * ax + dx - px * size[0]
            y = parent[1] + parent[3] * (1 - ay) - dy - (1 - py) * size[1]
        else:
            origin = (origin, CELL[0] / size[0], CELL[1] / size[1])
            x = y = 0
        left, sx, sy = origin
        for component in components:
            sprite = re.search(r"_SpriteName: (\w+)", component)
            if not sprite or sprite[1] == "Btn_Xem":
                continue
            image = images[sprite[1]].resize((round(size[0] * sx), round(size[1] * sy)), Image.Resampling.LANCZOS)
            sheet.alpha_composite(image, (left + round(x * sx), round(y * sy)))
        for key in re.findall(r"  - {fileID: (\d+)", transform):
            if key in objects:
                child = re.search(r"m_GameObject: {fileID: (\d+)", objects[key])[1]
                paint(objects[child], (x, y, *size), origin)

    for i, name in enumerate(BUTTONS):
        [button] = [obj for obj in objects.values() if obj.startswith("GameObject:") and f"  m_Name: Button {name}\n" in obj]
        paint(button, None, i * CELL[0])
    for name, pos, size in [
        ("background_right", (0, 846), (689, 153)),
        ("banner_napthe", (0, 664), (689, 153)),
        ("Btn_Xem", (692, 664), (204, 55)),
        ("Btn_Thu", (692, 724), (204, 55)),
        ("Btn_Nhan", (692, 784), (196, 60)),
        ("trangthai_2", (900, 664), (120, 98)),
    ]:
        sheet.alpha_composite(images[name].resize(size, Image.Resampling.LANCZOS), pos)
    sheet.save(out / "recharge.png", optimize=True)
