"""Assemble the main menu using the pinned prefab's direct sprites and atlas references."""
from io import BytesIO
import re

from PIL import Image
import UnityPy

from inputs import read
from sprite_image import picture

PREFABS = "Assets/Resources/KiemVu/Prefabs/UINew/MainGame/MainUI/"
CELL = 110
BUTTONS = (
    ("Token Shop", "btn_shop"),
    ("Seashell Circle", "btn_welfare_bg", "beike"),
    ("Welfare First Recharge", "btn_firstrecharge"),
    ("Welfare", "btn_welfare"),
    ("Activity List", "btn_activity"),
    ("Ranking", "btn_ranking"),
    ("Player Pray", "btn_welfare_bg", "btn_cooling"),
)


def build(out):
    prefab = read("Client", PREFABS + "UITopFunctionButtons.prefab").decode()
    hint = read("Client", PREFABS + "UIActivityHint.prefab").decode()
    if "_SpriteName: cham" not in hint or prefab.count("_SpriteName: btn_prev") != 2:
        raise ValueError("Unexpected indicator or toggle in top menu")
    entries = re.split(r"^--- !u!", prefab, flags=re.M)
    objects, transforms, images = {}, {}, {}
    for entry in entries:
        if entry.startswith("1 &"):
            name = re.search(r"  m_Name: (.*)", entry)[1]
            objects[entry.splitlines()[0][3:]] = name
        if entry.startswith("224 &") and " stripped" not in entry.splitlines()[0]:
            obj = re.search(r"m_GameObject: {fileID: (\d+)}", entry)[1]
            parent = re.search(r"m_Father: {fileID: (\d+)}", entry)[1]
            transforms[obj] = (entry.splitlines()[0][5:], parent)
        sprite = re.search(r"m_Sprite: {fileID: 21300000, guid: (\w+)", entry)
        if sprite:
            obj = re.search(r"m_GameObject: {fileID: (\d+)}", entry)[1]
            images[obj] = sprite[1]

    def layer(obj, name):
        path = "Assets/Resources/NewSkin/" + name + ".png"
        if "guid: " + images[obj] not in read("Client", path + ".meta").decode():
            raise ValueError("Unexpected sprite for " + name)
        image = Image.open(BytesIO(read("Client", path))).convert("RGBA")
        return image.resize((CELL, CELL), Image.Resampling.LANCZOS)

    cells = []
    for title, name, *overlay in BUTTONS:
        [button] = [key for key, value in objects.items() if value == "Button Open " + title]
        image = layer(button, name)
        if overlay:
            [child] = [key for key in images if transforms[key][1] == transforms[button][0]]
            image.alpha_composite(layer(child, overlay[0]))
        cells.append(image)

    source = UnityPy.load(read("ClientResources", "UI_0/Data/Resources/UI/MainGame/MainUI.unity3d"))
    sprites = [entry.read() for entry in source.objects if entry.type.name == "Sprite"]
    [dot] = [picture(entry) for entry in sprites if entry.m_Name == "cham"]
    [arrow] = [picture(entry) for entry in sprites if entry.m_Name == "btn_prev" and entry.image.size == (50, 50)]
    cells.extend((dot, arrow.transpose(Image.Transpose.ROTATE_270), arrow.transpose(Image.Transpose.ROTATE_90)))
    sheet = Image.new("RGBA", (CELL * len(cells), CELL))
    for index, image in enumerate(cells):
        sheet.paste(image, (CELL * index, 0))
    # The last three cells only use the top 50 pixels for hint and arrows.
    sign = read("Client", "Assets/Resources/KiemVu/Prefabs/UINew/UICore/UIRoleShopName.prefab").decode()
    if "_SpriteName: Title_shop (2)" not in sign:
        raise ValueError("Unexpected stall sign sprite")
    [plate] = [picture(entry) for entry in sprites if entry.m_Name == "Title_shop (2)"]
    if plate.size != (317, 45) or sheet.crop((776, 58, 1093, 103)).getbbox():
        raise ValueError("Cannot fit stall sign below controls")
    sheet.paste(plate, (776, 58))
    sheet.save(out / "top_functions.png", optimize=True)
