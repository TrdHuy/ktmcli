"""Resolve the chat prefab's sprite references in serialized order."""
import io
import re

from PIL import Image
from inputs import CLIENT, git, read


def atlas():
    paths = git("Client", "ls-tree", "-r", "--name-only", CLIENT, "Assets/Resources").decode().splitlines()
    [sheet] = [p for p in paths if p.endswith("/Emoji/Emoji.png")]
    [prefab] = [p for p in paths if p.endswith("/MainGame/UIChat.prefab")]
    meta = read("Client", sheet + ".meta").decode()
    source = Image.open(io.BytesIO(read("Client", sheet))).convert("RGBA")
    guid = re.search(r"^guid: (\w+)", meta, re.M)[1]
    rects = {}
    for row in meta.split("\n    - serializedVersion: ")[1:]:
        key = re.search(r"\n      internalID: (-?\d+)", row)
        if not key:
            continue
        x, y, w, h = [int(re.search(r"\n        " + field + r": (\d+)", row)[1])
                      for field in ("x", "y", "width", "height")]
        rects[key[1]] = (x, source.height-y-h, x+w, source.height-y)
    content = read("Client", prefab).decode().split("  UI_Stickers:\n", 1)[1]
    refs = []
    for line in content.splitlines():
        if not line.startswith("  - "):
            break
        ref = re.search(r"fileID: (-?\d+), guid: (\w+)", line)
        if not ref or ref[2] != guid:
            raise ValueError("Sticker atlas mismatch")
        refs.append(ref[1])
    if len(refs) != 148:
        raise ValueError("Review chat sticker count")
    result = Image.new("RGBA", (16*32, 10*32))
    for i, key in enumerate(refs):
        icon = source.crop(rects[key])
        if not icon.getbbox():
            raise ValueError(f"Empty sticker {i}")
        icon.thumbnail((32, 32))
        result.paste(icon, (i%16*32 + (32-icon.width)//2, i//16*32 + (32-icon.height)//2))
    return result
