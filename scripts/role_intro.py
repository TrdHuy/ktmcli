"""Extract the two selection animations from pinned inputs for the selection pack."""

import json
import re
import sys
from pathlib import Path

import UnityPy
from PIL import Image

from inputs import read


def build(out):
    prefab = read("Client", "Assets/Resources/KiemVu/Prefabs/UINew/RoleManager/UIRoleManager.prefab").decode()
    objects = dict(re.findall(r"^--- !u!\d+ &(\d+)\n(.*?)(?=^--- |\Z)", prefab, re.M | re.S))
    bundle = UnityPy.load(read("ClientResources", "UI_0/Data/Resources/UI/CreateRole.unity3d"))
    sprites = {o.peek_name(): o for o in bundle.objects if o.type.name == "Sprite"}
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
            image = sprites[name].read().image.convert("RGBA")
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
