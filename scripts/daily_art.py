"""Assemble the two daily reward banners, call to action and progress bar."""
from PIL import Image

from recharge_art import sprites


def build(out):
    regions = {"OnlineBanner": (0, 0), "banner_dangnhap": (0, 200), "Btn_Nhan": (0, 400),
               "background_load": (200, 400), "background_load_active": (330, 400),
               "Icon_TheThuong": (342, 400)}
    sheet = Image.new("RGBA", (1024, 492))
    for key, image in sprites("Welfare", set(regions)).items():
        sheet.alpha_composite(image, regions[key])
    sheet.save(out / "daily.png", optimize=True)
