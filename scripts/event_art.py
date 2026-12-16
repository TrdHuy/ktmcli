"""Pack the event details and streak sprites for the private world bundle."""

from io import BytesIO
from PIL import Image
from recharge_art import sprites


def build(out):
    regions = {
        "Background_ThongTin": (0, 0, 434, 367),
        "Background_TongKim": (436, 0, 511, 242),
        "btn_prev": (436, 244, 68, 68),
        "btn_next": (506, 244, 68, 68),
        "btn_todoi": (576, 244, 193, 53),
        "icon": (771, 244, 17, 20),
    }
    sheet = Image.new("RGBA", (1020, 532))
    numbers = [(95, 140), (65, 148), (93, 139), (97, 146), (96, 155),
               (94, 149), (99, 138), (95, 149), (97, 148), (96, 161)]
    for digit, (w, h) in enumerate(numbers):
        regions[str(digit)] = (102*digit, 369, w, h)
    for name, image in sprites("MiniEventBroadboard", set(regions)).items():
        x, y, w, h = regions[name]
        if image.size != (w, h):
            raise ValueError(f"Unexpected event sprite dimensions for {name}")
        sheet.alpha_composite(image, (x, y))
    encoded = BytesIO()
    sheet.save(encoded, format="WEBP", lossless=True, method=5)
    if encoded.tell() > 400_000:
        raise ValueError("Event sheet exceeds world pack budget")
    (out / "event_board.webp").write_bytes(encoded.getvalue())
