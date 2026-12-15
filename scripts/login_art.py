"""Extract the sign-in and realm controls from the pinned client UI bundles."""
from PIL import Image
import UnityPy

from inputs import read


def build(out):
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
            sprite = source[name].read().image.convert("RGBA")
            atlas.paste(sprite.resize((w, h), Image.Resampling.LANCZOS), (x, y))
    atlas.save(out / "login_controls.png", optimize=True)
