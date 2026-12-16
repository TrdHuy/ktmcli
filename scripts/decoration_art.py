"""Pack the two underlay label animations from the private client bundles."""
import re

from PIL import Image

from inputs import read
from recharge_art import sprites
from top_art import PREFABS


def assemble():
    sheet = Image.new("RGBA", (1792, 1016))
    for name, count, columns, origin, size in [
        ("TextAutoFindPath", 48, 8, 0, (224, 76)),
        ("TextAutoAttack", 30, 7, 456, (254, 112)),
    ]:
        prefab = read("Client", PREFABS + "UI" + name + ".prefab").decode()
        sequence = re.findall(r"^    SpriteName: (\d+)$", prefab, re.M)
        expected = {"_AutoStart": 1, "_Repeat": 1, "_FirstDuration": 2, "_RepeatDuration": 2,
                    "_RepeatFromID": 0, "_RepeatToID": count - 1}
        if len(sequence) != count or any(f"  {key}: {value}\n" not in prefab for key, value in expected.items()):
            raise ValueError(f"Unexpected timeline for {name}")
        frames = sprites(name, set(sequence))
        for index, key in enumerate(sequence):
            frame = frames[key]
            if frame.size != size:
                raise ValueError(f"Unexpected dimensions for {name} frame {key}")
            sheet.paste(frame, (index % columns * size[0], origin + index // columns * size[1]))
    return sheet


def build(out):
    assemble().save(out / "decoration.png", optimize=True)
