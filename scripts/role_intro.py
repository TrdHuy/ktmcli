"""Extract the two selection animations from pinned inputs for the selection pack."""

import io
import json
import re
import sys
from pathlib import Path

import UnityPy
from PIL import Image

from inputs import CLIENT, git, read
from sprite_image import picture


def dialog(out):
    sheet = Image.open(io.BytesIO(read("Client", "Assets/Resources/KiemVu/Images/UI/MessageBox.png")))
    if sheet.size != (1024, 1024):
        raise ValueError("Unexpected prompt sheet size")
    # The pinned metadata stores lower-left coordinates for each sprite.
    atlas = Image.new("RGBA", (700, 457))
    for x, y, width, height, destination in [
        (1, 623, 700, 400, (0, 0)),
        (703, 968, 160, 55, (0, 402)),
        (703, 911, 160, 55, (162, 402)),
    ]:
        top = sheet.height - y - height
        atlas.paste(sheet.crop((x, top, x + width, top + height)), destination)
    atlas.save(out / "role_intro_dialog.png")


def download_bar(out):
    bundle = UnityPy.load(read("ClientResources", "UI_0/Data/Resources/UI/LoadingResources.unity3d"))
    [title] = [obj.read() for obj in bundle.objects if obj.type.name == "Sprite" and obj.read().m_Name == "title_file"]
    picture(title).save(out / "role_intro_loading_title.png", optimize=True)
    for suffix in ("bg", "fill", "thumb"):
        art = read("Client", f"Assets/Resources/KiemVu/Images/UI/loading_{suffix}.png")
        (out / f"role_intro_loading_{suffix}.png").write_bytes(art)


def welcome(out):
    from recharge_art import sprites

    images = sprites("WelcomeDialog", {"Background", "ButtonOK"})
    if images["Background"].size != (1448, 1027) or images["ButtonOK"].size != (147, 71):
        raise ValueError("Unexpected welcome frame or button dimensions")
    images["Background"].save(out / "role_intro_welcome.webp", quality=91)
    images["ButtonOK"].save(out / "role_intro_ok.png")


def build(out):
    dialog(out)
    download_bar(out)
    welcome(out)
    prefab = read("Client", "Assets/Resources/KiemVu/Prefabs/UINew/RoleManager/UIRoleManager.prefab").decode()
    objects = dict(re.findall(r"^--- !u!\d+ &(\d+)\n(.*?)(?=^--- |\Z)", prefab, re.M | re.S))
    bundle = UnityPy.load(read("ClientResources", "UI_0/Data/Resources/UI/CreateRole.unity3d"))
    sprites = {o.peek_name(): o for o in bundle.objects if o.type.name == "Sprite"}
    export_skin(out, objects, sprites)
    clips = []
    for sex, key in enumerate(("male", "female")):
        model = objects[re.search(rf"^  {key}: {{fileID: (\d+)", prefab, re.M)[1]]
        parts = [objects[k] for k in re.findall(r"component: {fileID: (\d+)", model)]
        animation = next(x for x in parts if "_Sprites:" in x)
        transform = next(x for x in parts if "m_LocalScale:" in x)
        scale = int(re.search(r"m_LocalScale: {x: (\d+),", transform)[1])
        params = dict(re.findall(r"^  _(\w+): ([\d.]+)$", animation, re.M))
        frames = []
        for row in animation.split("  - BundleDir: ")[1:]:
            name = re.search(r"SpriteName: (\S+)", row)[1]
            ox, oy = map(int, re.search(r"Offset: {x: (-?\d+), y: (-?\d+)}", row).groups())
            image = picture(sprites[name].read())
            box = image.getbbox()
            # Retain the offset of the cropped pixels from the centered Unity pivot.
            x = ox + scale * (box[0] - image.width / 2)
            y = -oy + scale * (box[1] - image.height / 2)
            frames.append((image.crop(box), x, y))
        start, stop = int(params["RepeatFromID"]), int(params["RepeatToID"])
        if not 0 <= start < stop <= len(frames):
            raise ValueError("Invalid selection animation loop")
        sheet, regions = pack(frames)
        sheet.save(out / f"role_intro_{sex}.png", compress_level=3)
        clips.append(dict(frames=regions, scale=scale, start=start, stop=stop,
                          first=float(params["FirstDuration"]), repeat=float(params["RepeatDuration"])))
    (out / "role_intro.json").write_text(json.dumps(clips, separators=(",", ":")), encoding="utf8")


def export_skin(out, objects, sprites):
    select = UnityPy.load(read("ClientResources", "UI_0/Data/Resources/UI/SelectRole.unity3d"))
    buttons = {o.peek_name(): o for o in select.objects if o.type.name == "Sprite"}
    for key, source, name in (("scene", sprites, "Background"), ("back", sprites, "Btn_Back"),
                              ("slot", buttons, "Class_Khung_NV"), ("picked", buttons, "Class_Khung_Hover"),
                              ("exit", buttons, "Btn_ThoatGame"), ("enter", buttons, "Btn_VaoGame")):
        picture(source[name].read()).save(out / f"role_intro_{key}.png")
    # The top-right image is a direct reference instead of an atlas sprite.
    logo = next(row for row in objects.values() if "\n  m_Name: Image\n" in row)
    parts = [objects[k] for k in re.findall(r"component: {fileID: (\d+)", logo)]
    guid = next(match[1] for row in parts if (match := re.search(r"m_Sprite: {fileID: 21300000, guid: (\w+)", row)))
    ref = git("Client", "grep", "-l", guid, CLIENT, "--", "*.png.meta").decode().strip()
    path = ref.split(":", 1)[1].removesuffix(".meta")
    (out / "role_intro_logo.png").write_bytes(read("Client", path))
    # The first-screen prefab uses the same logo on a separate backdrop.
    (out / "role_intro_first.png").write_bytes(
        read("Client", "Assets/Resources/KiemVu/Images/Logo/ktbackground1.png")
    )


def pack(frames):
    regions = [None] * len(frames)
    x = y = 1
    height = width = 0
    for i in sorted(range(len(frames)), key=lambda k: -frames[k][0].height):
        image, dx, dy = frames[i]
        if x + image.width + 1 > 3072:
            x, y = 1, height + 1
        regions[i] = [x, y, image.width, image.height, dx, dy]
        x += image.width + 2
        width = max(width, x - 1)
        height = max(height, y + image.height + 1)
    if max(width, height) > 4096:
        raise ValueError("Selection artwork exceeds mobile texture limit")
    sheet = Image.new("RGBA", (width, height))
    for region, (image, _, _) in zip(regions, frames):
        sheet.paste(image, tuple(region[:2]))
    return sheet, regions


if __name__ == "__main__":
    target = Path(sys.argv[1])
    target.mkdir(parents=True, exist_ok=True)
    build(target)
