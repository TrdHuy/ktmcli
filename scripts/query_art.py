"""Build the loading overlay in prefab order from the pinned sprite atlas."""

import argparse
from pathlib import Path
import re

from PIL import Image

from inputs import read
from recharge_art import sprites


def build(out):
    prefab = read("Client", "Assets/Resources/KiemVu/Prefabs/UINew/LoadingProgress/UILoadingProgress.prefab").decode()
    names = re.findall(r"^  - (loading_\d+)\s*$", prefab, re.M)
    if len(names) != 10 or len(set(names)) != 10 or not re.search(r"^  _Duration: 1$", prefab, re.M):
        raise ValueError("Loading animation timing or frames changed")
    frames = sprites("LoadingProgress", set(names))
    strip = Image.new("RGBA", (150 * len(names), 150))
    for index, name in enumerate(names):
        frame = frames[name]
        if frame.size != (150, 150):
            raise ValueError(f"Unexpected dimensions for {name}")
        strip.paste(frame, (index * 150, 0))
    strip.save(out / "query_progress.png", optimize=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    build(args.output)
