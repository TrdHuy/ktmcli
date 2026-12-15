"""Export ground sprites separately from inventory icons."""

from inputs import read

BUNDLE = "Resources/Item/MapSprite.unity3d"
PREFIX = BUNDLE + "/MapSprite/"
DEFAULT = "hoicham_nho"


def build_drops(out, catalog, icons):
    import UnityPy

    asset = UnityPy.load(read("ClientResources", "Item_0/Data/" + BUNDLE))
    [sheet] = [o.read().image for o in asset.objects if o.type.name == "Texture2D"]
    pivots = {}
    for obj in asset.objects:
        if obj.type.name != "Sprite":
            continue
        sprite = obj.read()
        assert sprite.m_RD.settingsRaw == 64
        rect = sprite.m_Rect
        x, y = int(rect.x), sheet.height - int(rect.y + rect.height)
        w, h = int(rect.width), int(rect.height)
        assert 0 <= x < x + w <= sheet.width and 0 <= y < y + h <= sheet.height
        key = PREFIX + sprite.m_Name
        assert key not in icons
        icons[key] = [3, x, y, w, h]
        pivot = sprite.m_Pivot
        if (pivot.x, pivot.y) != (0.5, 0.5):
            pivots[key] = [round(pivot.x * w, 4), round((1 - pivot.y) * h, 4)]
    assert PREFIX + DEFAULT in icons and PREFIX + DEFAULT not in pivots
    for item in catalog.values():
        key = "/".join(
            item[k] for k in ("MapSpriteBundleDir", "MapSpriteAtlasName", "View")
        )
        if key in pivots:
            item["GroundPivot"] = pivots[key]
    sheet.save(out / "items3.png")
