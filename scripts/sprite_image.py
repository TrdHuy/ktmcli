"""Lấy hình của Sprite Unity và chặn hình trong suốt hoàn toàn lọt vào gói nội dung.

UnityPy cắt Sprite kiểu Tight theo lưới tam giác. Với vài Sprite, lưới đó không khớp ảnh gốc nên
sprite.image bị cụt hoặc trong suốt hoàn toàn, dù ảnh gốc có đủ hình.
"""
import io
import math

from PIL import Image


def blank(image):
    return image.convert("RGBA").getchannel("A").getextrema()[1] == 0


def crop(sprite):
    """Cắt theo textureRect. Gốc tọa độ của Unity nằm ở góc dưới bên trái."""
    source = sprite.m_RD
    sheet = source.texture.read().image.convert("RGBA")
    rect, shift = source.textureRect, source.textureRectOffset
    x, y = round(rect.x), round(rect.y)
    part = sheet.crop((x, sheet.height - y - round(rect.height), x + round(rect.width), sheet.height - y))
    turn = source.settingsRaw >> 2 & 15 if source.settingsRaw & 1 else 0
    flips = {1: Image.Transpose.FLIP_LEFT_RIGHT, 2: Image.Transpose.FLIP_TOP_BOTTOM,
             3: Image.Transpose.ROTATE_180, 4: Image.Transpose.ROTATE_270}
    if turn in flips:
        part = part.transpose(flips[turn])
    size = round(sprite.m_Rect.width), round(sprite.m_Rect.height)
    if part.size == size:
        return part
    full = Image.new("RGBA", size)
    full.paste(part, (round(shift.x), size[1] - round(shift.y) - part.height))
    return full


def visible(image):
    return sum(image.getchannel("A").histogram()[9:])


def picture(sprite):
    """Hình của Sprite. Dùng cách cắt theo textureRect khi lưới làm mất từ 1/10 phần nhìn thấy."""
    image = sprite.image.convert("RGBA")
    # textureRect là NaN khi Sprite không có vùng ảnh riêng. Khi đó không có gì để cắt lại.
    if math.isnan(sprite.m_RD.textureRect.x):
        return image
    whole = crop(sprite)
    return whole if visible(whole) > visible(image) * 1.1 else image


def reject_blank(files):
    """files: {tên: nội dung}. Báo lỗi kèm tên mọi hình không có điểm ảnh nào thấy được."""
    bad = [name for name, data in sorted(files.items())
           if name.endswith((".png", ".webp")) and blank(Image.open(io.BytesIO(data)))]
    if bad:
        raise ValueError("Hình trong suốt hoàn toàn: " + ", ".join(bad))
