"""Hình bị lưới tam giác cắt mất được lấy lại, và gói có hình trong suốt hoàn toàn bị từ chối."""
import io
from types import SimpleNamespace as Fake

from PIL import Image, ImageDraw

from sprite_image import picture, reject_blank

# Ảnh gốc 64x64. Hình cần lấy là ô đỏ 20x10, góc dưới bên trái ở (8, 4) theo cách tính của Unity.
SHEET = Image.new("RGBA", (64, 64))
ImageDraw.Draw(SHEET).rectangle((8, 50, 27, 59), "red")
RED = Image.new("RGBA", (20, 10), "red")


def sprite(cut, x=8.0):
    area = Fake(x=x, y=4.0, width=20.0, height=10.0)
    texture = Fake(read=lambda: Fake(image=SHEET))
    return Fake(m_Name="huy_hieu", image=cut, m_Rect=area,
                m_RD=Fake(texture=texture, textureRect=area, textureRectOffset=Fake(x=0.0, y=0.0), settingsRaw=64))


half = RED.copy()
half.paste((0, 0, 0, 0), (10, 0, 20, 10))
for cut in (Image.new("RGBA", (20, 10)), half, RED):
    assert picture(sprite(cut)).tobytes() == RED.tobytes()
# Phần thừa rất nhỏ ở rìa là của hình bên cạnh trong ảnh gốc, nên giữ cách cắt theo lưới.
near = RED.copy()
near.putpixel((0, 0), (0, 0, 0, 0))
assert picture(sprite(near)).tobytes() == near.tobytes()
assert picture(sprite(near, float("nan"))).tobytes() == near.tobytes()


def png(image):
    stream = io.BytesIO()
    image.save(stream, "PNG")
    return stream.getvalue()


reject_blank({"tot.png": png(RED), "index.json": b"{}"})
try:
    reject_blank({"tot.png": png(RED), "trong.png": png(Image.new("RGBA", (4, 4)))})
except ValueError as error:
    assert "trong.png" in str(error) and "tot.png" not in str(error)
else:
    raise AssertionError("Không phát hiện hình trong suốt")
print("PASS sprite image")
