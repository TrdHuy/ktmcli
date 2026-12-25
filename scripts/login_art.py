"""Extract the sign-in and realm controls from the pinned client UI bundles."""
from io import BytesIO

from PIL import Image, ImageDraw, ImageFont

from inputs import read
from sprite_image import picture


def build_challenge(out):
    # Two font rows of 36 glyphs each, followed by the fixed instruction.
    # Only pixels needed by the local challenge enter the private runtime pack.
    alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
    alpha = Image.new("L", (864, 720))
    draw = ImageDraw.Draw(alpha)
    for index, name in enumerate(("UTM Cafeta.ttf", "RetroVintage-Regular.otf")):
        font = ImageFont.truetype(BytesIO(read("Client", "Assets/Resources/Font/" + name)), 50)
        for slot, ch in enumerate(alphabet):
            row, col = divmod(index * 36 + slot, 9)
            center = (96 * col + 48, 80 * row + 40)
            x0, y0, x1, y1 = font.getbbox(ch, anchor="mm")
            if x0 <= -48 or x1 >= 48 or y0 <= -40 or y1 >= 40:
                raise ValueError("Challenge glyph exceeds atlas cell")
            draw.text(center, ch, fill=255, font=font, anchor="mm")
        if index == 0:
            draw.text((432, 680), "Chọn các ký tự được khoanh tròn!", fill=255, font=font, anchor="mm")
    atlas = Image.new("RGBA", alpha.size, "white")
    atlas.putalpha(alpha)
    atlas.save(out / "challenge_glyphs.png", optimize=True)


def build(out):
    import UnityPy

    build_challenge(out)
    atlas = Image.new("RGBA", (1024, 816))
    controls = {
        "LoginGame": {
            "input": (0, 0, 486, 78),
            "tabs_empty": (488, 0, 232, 78),
            "tabs_empty_active": (722, 0, 232, 78),
            "btn_empty": (0, 80, 315, 88),
        },
        "SelectServer": {
            "Btn_Left_MayChu": (317, 80, 300, 82),
            "Btn_Left_MayChu_Hover": (619, 80, 300, 82),
            "Btn_Right_Maychu": (0, 170, 540, 112),
            "Btn_DoiTaiKhoan": (542, 170, 274, 102),
            "Btn_Tot": (818, 170, 31, 31),
            "Icon_Ban": (851, 170, 31, 31),
            "Icon_Day": (884, 170, 31, 31),
            "Icon_Baotri": (917, 170, 31, 31),
            "Background_Maychu": (0, 364, 908, 452),
        },
        "PlayNow": {"Btn_ChoiNgay": (0, 284, 282, 78), "Input_text": (284, 284, 510, 70)},
    }
    for bundle, regions in controls.items():
        raw = read("ClientResources", f"UI_0/Data/Resources/UI/{bundle}.unity3d")
        source = {obj.peek_name(): obj for obj in UnityPy.load(raw).objects if obj.type.name == "Sprite"}
        for name, (x, y, w, h) in regions.items():
            sprite = picture(source[name].read())
            atlas.paste(sprite.resize((w, h), Image.Resampling.LANCZOS), (x, y))
    atlas.save(out / "login_controls.png", optimize=True)
