"""Extract the creation controls into the same private pack as the role picker."""

import sys
from pathlib import Path

import UnityPy

from inputs import read
from sprite_image import picture


def build(out):
    bundle = UnityPy.load(read("ClientResources", "UI_0/Data/Resources/UI/CreateRole.unity3d"))
    sprites = {obj.peek_name(): obj for obj in bundle.objects if obj.type.name == "Sprite"}
    for key, name in (("male", "Btn_Nam"), ("male_on", "Btn_Nam_hover"),
                      ("female", "Btn_Nu"), ("female_on", "Btn_Nu_hover"),
                      ("name", "Input_Name"), ("create", "Btn_TaoNhanVat")):
        picture(sprites[name].read()).save(out / f"role_intro_{key}.png")


if __name__ == "__main__":
    target = Path(sys.argv[1])
    target.mkdir(parents=True, exist_ok=True)
    build(target)
