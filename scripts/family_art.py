"""Extract the family information window from the pinned private bundle."""
from PIL import Image

from recharge_art import sprites


def build(out):
    parts = {
        "Background_GiaToc": (0, 0), "bg_dachsachthanhvien": (0, 1000),
        "input_left_giatoc": (1044, 1000), "Btn_Close": (1480, 1000),
        "title_thongtin": (1044, 1254), "title_tonchi": (1044, 1316),
        "Title_right": (0, 1556), "right_menu_thanhviengiatoc": (0, 1618),
        "Right_Active": (0, 1680),
    }
    for index, name in enumerate(("btn_thaydoitonchi", "btn_yeucauthamgia", "btn_donxinvao",
                                  "btn_khaitru", "btn_doichuc", "btn_roitoc", "btn_quaylai",
                                  "btn_thaydoi", "btn_huybo", "btn_dongy", "btn_tuchoi")):
        parts[name] = (1044 + 224*(index % 2), 1378 + 74*(index // 2))
    sheet = Image.new("RGBA", (1588, 1824))
    for name, image in sprites("Family", set(parts)).items():
        sheet.paste(image, parts[name])
    sheet.save(out / "family.webp", quality=93, method=6)
