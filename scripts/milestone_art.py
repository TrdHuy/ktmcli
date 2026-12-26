"""Build a private panel sheet and the reward and selection animations."""
import re

from PIL import Image
import UnityPy

from inputs import read
from recharge_art import sprites
from top_art import PREFABS
from sprite_image import picture


def build(out):
    root = PREFABS.rsplit("MainUI/", 1)[0]
    welfare = read("Client", root + "Welfare/UIWelfare.prefab").decode()
    sheet = Image.new("RGBA", (1819, 1760))
    positions = {"banner_thuongcap": (0, 0), "banner_tichluydangnhap": (0, 200),
                 "Background_right": (0, 400), "background_bottom": (0, 572),
                 "btn_nhan": (0, 685), "trangthai_1": (144, 685), "trangthai_2": (280, 685)}
    for name, image in sprites("Welfare", set(positions)).items():
        if f"_SpriteName: {name}\n" not in welfare:
            raise ValueError(f"Unreferenced reward sprite {name}")
        sheet.alpha_composite(image, positions[name])
    source = UnityPy.load(read("ClientResources", "UI_0/Data/Resources/UI/MainGame/Animation.unity3d"))
    clips = {}
    for state, variant in enumerate((5, 1, 2, "")):
        atlas = f"ItemBoxAnimation{variant}"
        prefab = read("Client", root + f"Animation/ItemBox/UI{atlas}.prefab").decode()
        names = re.findall(r"^  - (Comp 1_\d+)$", prefab, re.M)
        if len(names) != (30 if variant else 24) or "_Duration: 2" not in prefab:
            raise ValueError(f"Unexpected animation {atlas}")
        for index, name in enumerate(names):
            clips[(atlas, name)] = (index % 10 * 80, 800 + state * 240 + index // 10 * 80)
    for entry in source.objects:
        if entry.type.name != "Sprite":
            continue
        sprite = entry.read()
        pos = clips.pop((sprite.m_RD.texture.read().m_Name, sprite.m_Name), None)
        if pos:
            sheet.alpha_composite(picture(sprite).resize((80, 80), Image.Resampling.LANCZOS), pos)
    if clips:
        raise ValueError(f"Missing {len(clips)} reward frames")
    npc = sprites("NPCDialog", {"background", "background_btn", "Btn_Close"})
    for name, pos, size in (("background", (1024, 0), (795, 955)),
                            ("background_btn", (1024, 955), (637, 65)),
                            ("Btn_Close", (1661, 955), (57, 57))):
        if npc[name].size != size:
            raise ValueError(f"Unexpected dialogue sprite size {name}")
        sheet.alpha_composite(npc[name], pos)
    sheet.save(out / "milestones.png", optimize=True)
