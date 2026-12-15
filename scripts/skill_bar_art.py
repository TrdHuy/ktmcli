"""Pack the pinned skill bar sprites for the private world archive."""
from io import BytesIO

from PIL import Image

from inputs import read
from recharge_art import sprites


def build_skill_bar(out):
    # Row-major 10x9, 96px per cell. Preserve the prefab animation order.
    keys = ["Skill Border Big", "Skill Border Normal", "Btn_KyNang_Aura"]
    done = [f"791-{i}" for i in range(1, 16)]
    auto = ["Icon_Auto", "Icon_Auto_Active", "Icon_AutoPK", "Icon_AutoPK_Active"]
    glow = [str(i) for i in range(1, 63)]
    images = sprites("MainUI", set(keys + done))
    images.update(sprites("AutoFight", set(auto)))
    images.update(sprites("AuraEffect", set(glow)))
    for state in ("normal", "select"):
        images[state] = Image.open(BytesIO(read("Client", f"Assets/Resources/NewSkin/btn_bg1_{state}.png")))
    sheet = Image.new("RGBA", (960, 864))
    for i, key in enumerate(keys + auto + ["normal", "select"] + done + glow):
        icon = images[key].convert("RGBA").resize((96, 96), Image.Resampling.LANCZOS)
        sheet.paste(icon, (i % 10 * 96, i // 10 * 96))
    target = out / "skill_bar.webp"
    sheet.save(target, quality=88, method=6)
    assert target.stat().st_size <= 400 * 1024
