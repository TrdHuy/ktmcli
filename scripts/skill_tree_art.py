"""Build the skill allocation sheet from the pinned UI bundles."""
from PIL import Image

from recharge_art import sprites


def build(out):
    atlas = Image.new("RGBA", (1588, 1220))
    parts = {"Background": (0, 0, 1588, 999), "Background_skills": (0, 999, 710, 150),
             "btn_thietlapkynangtay": (710, 999, 330, 70), "Btn_XacNhan": (1040, 999, 230, 70),
             "Btn_close": (1270, 999, 64, 64), "Btn_tabs": (710, 1069, 220, 70),
             "Btn_tabs_active": (930, 1069, 220, 70)}
    for i, name in enumerate(("Icon_plus", "Icon_plus_active", "Icon_mins", "Icon_mins_active")):
        parts[name] = (70*i, 1149, 70, 70)
    for name, image in sprites("SkillTree", set(parts)).items():
        x, y, w, h = parts[name]
        atlas.paste(image.resize((w, h), Image.Resampling.LANCZOS), (x, y))
    avatar = sprites("MainUI", {"Avarta_ClassKhac"})["Avarta_ClassKhac"]
    atlas.paste(avatar.resize((130, 130), Image.Resampling.LANCZOS), (1334, 999))
    atlas.save(out / "skill_tree.webp", quality=86, method=4)
