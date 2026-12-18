"""Check the runner on generated frames with the actual packaged close glyph."""
from PIL import Image, ImageDraw
from tooltip_probe import close_glyph, food_preview, locate


def verify():
    glyph = close_glyph()
    for comparison in (False, True):
        for action in (False, True):
            for size in [(1920, 1080), (2340, 1080), (1280, 720)]:
                for height in (414, 600, 1049):
                    frame = Image.new("RGB", size, (22, 15, 28))
                    scale = min(size[0] / 2230, size[1] / 1080)
                    card_left = size[0]/2 + (410 * comparison - 400 - 60 * action) * scale
                    card_top = (size[1] - height * scale) / 2
                    tile = glyph.resize((int(45.66 * scale), int(51.49 * scale)), Image.Resampling.BILINEAR)
                    origin = (round(card_left + 739*scale), round(card_top + 13.76*scale))
                    frame.paste(tile, origin, tile)
                    x, y = (860, 146.94) if action else (761.8, 39.5)
                    result = locate(frame, action=action)
                    assert result and abs(result[0] - card_left - x*scale) < 3
                    assert abs(result[1] - card_top - y*scale) < 3
                    assert not food_preview(frame)
                    ImageDraw.Draw(frame).ellipse((card_left + 702*scale, card_top + 102*scale,
                                                   card_left + 752*scale, card_top + 152*scale),
                                                  fill=(254, 195, 25))
                    assert food_preview(frame)
    for color in [(255, 255, 255), (5, 2, 36)]:
        assert locate(Image.new("RGB", (1920, 1080), color)) is None
    print("PASS 36 tooltip layout and preview fixtures plus absent controls")


if __name__ == "__main__":
    verify()
