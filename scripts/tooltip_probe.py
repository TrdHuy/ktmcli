"""Locate a tooltip by its close glyph on a single local journey frame."""
from functools import lru_cache
from io import BytesIO
from pathlib import Path
from zipfile import ZipFile

from PIL import Image


@lru_cache(maxsize=1)
def close_glyph():
    with ZipFile(Path("out/http/v2/world.zip")) as world:
        with Image.open(BytesIO(world.read("tooltip.webp"))) as image:
            return image.crop((182, 0, 224, 50)).convert("RGBA")


def locate(image, *, action=False):
    # A second card adds 820 canvas units on the left. The action rail adds 120
    # on the right. The card top also varies with text wrapping and button count.
    factor = min(image.width / 2230, image.height / 1080)
    glyph = close_glyph().resize((round(45.66 * factor), round(51.49 * factor)))
    reference = glyph.convert("L")
    offsets = []
    for x in range(1, glyph.width, 3):
        for y in range(1, glyph.height, 3):
            alpha = glyph.getpixel((x, y))[3]
            if alpha > 248 or alpha < 5:
                # The card beneath the transparent corners is nearly black.
                offsets.append((x - glyph.width // 2, y - glyph.height // 2,
                                reference.getpixel((x, y)) if alpha > 248 else 15))
    frame = image.convert("L").load()
    best = float("inf")
    for comparison in (False, True):
        for rail in ([True] if action else [False, True]):
            center = round(image.width / 2 + factor * (361.8 + 410 * comparison - 60 * rail))
            for x in range(center - 2, center + 3):
                for y in range(glyph.height, round(image.height / 2)):
                    if frame[x, y] < 180:
                        continue
                    error = sum(abs(frame[x + dx, y + dy] - expected)
                                for dx, dy, expected in offsets) / len(offsets)
                    if error < best:
                        best, result = error, (x, y)
    if best > 34:
        return None
    if action:
        return round(result[0] + 98.2 * factor), round(result[1] + 107.44 * factor)
    return result


def food_preview(image):
    center = locate(image)
    if not center:
        return False
    factor = min(image.width / 2230, image.height / 1080)
    x, y = center[0] - 34.8 * factor, center[1] + 87.5 * factor
    extent = 55 * factor
    icon = image.crop((x - extent, y - extent, x + extent, y + extent)).convert("RGB")
    yellow = sum(r > 180 and g > 125 and b < 90 for r, g, b in icon.getdata())
    return yellow > 0.05 * icon.width * icon.height
