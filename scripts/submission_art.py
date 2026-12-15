"""Pack the two hand-in screens from the pinned submission bundle."""

from PIL import Image
from recharge_art import sprites


def build(out):
    pieces = {"bachground": (0, 0, 1416, 964), "btn_close": (626, 964, 57, 57),
              "btn_xacnhan": (683, 964, 294, 62), "input_mota": (0, 964, 626, 214)}
    sheet = Image.new("RGBA", (1416, 1178))
    for key, image in sprites("InputItems", set(pieces)).items():
        x, y, w, h = pieces[key]
        if image.size != (w, h):
            raise ValueError(f"Unexpected hand-in sprite dimensions for {key}")
        sheet.alpha_composite(image, (x, y))
    sheet.save(out / "submission.png", optimize=True)
