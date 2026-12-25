"""Pack the NPC shop frame, tabs, cards and purchase controls."""
from PIL import Image

from recharge_art import sprites

# client/src/ui/shop_art.gd reads the same table.
REGIONS = {
    "Background": (0, 0, 1588, 1002),
    "Background__Show_VP": (1588, 0, 700, 466),
    "Backgorund_show": (1588, 466, 320, 320),
    "Btn_MuaVp": (1908, 466, 95, 152),
    "Btn_MuaVp_Active": (2003, 466, 95, 152),
    "Btn_MuaLai": (2098, 466, 95, 152),
    "Btn_MuaLai_Active": (2193, 466, 95, 152),
    "Btn_Mua": (1908, 618, 220, 100),
    "Input_SL_VP": (2128, 618, 130, 70),
    "Icon_plus": (1908, 718, 70, 70),
    "Icon_plus_active": (1978, 718, 70, 70),
    "Icon_mins": (2048, 718, 70, 70),
    "Icon_mins_active": (2118, 718, 70, 70),
    "Btn_Close": (2188, 718, 64, 64),
    "Background_Show_ItemVP": (1588, 790, 570, 170),
    "Icon_Time": (2158, 790, 39, 43),
}


def build(out):
    source = sprites("Shop", set(REGIONS))
    sheet = Image.new("RGBA", (2288, 1002))
    for name, (x, y, width, height) in REGIONS.items():
        if source[name].size != (width, height):
            raise ValueError("Unexpected shop sprite " + name)
        sheet.paste(source[name], (x, y))
    sheet.save(out / "shop.webp", quality=92, method=4)
