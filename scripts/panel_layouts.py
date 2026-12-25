#!/usr/bin/env python3
"""Sinh hình và bố cục các bảng giao diện từ prefab Unity ở commit ghim trong inputs.py.

Thêm một bảng: thêm một dòng vào PANELS rồi chạy

    INPUT_ROOT=... python3 scripts/panel_layouts.py [thư mục ra]

Gặp thành phần chưa hỗ trợ thì script dừng và in đủ danh sách. Khi đó hỗ trợ nó trong unity_prefab.py, hoặc ghi vào
`logic` (script chỉ điều khiển dữ liệu) hay `skip` (cố ý bỏ qua, kèm lý do).

Kết quả là panels.json, một ảnh panel_<tên>.webp cho mỗi bảng và font UTM Cafeta của bản Unity (panel_font.ttf), đi
vào gói world. Đặt PANEL_FONT=0 để bỏ font, khi đó client dùng font mặc định của Godot. Cờ OS/2 fsType của font hạn chế
nhúng nên phải xác nhận quyền trước khi phát hành công khai.
"""
import json
import os
import sys
from collections import Counter
from functools import lru_cache
from pathlib import Path
from typing import NamedTuple

from PIL import Image

from inputs import REPOS, git, read
from unity_prefab import Prefab, layout, sprites_of, walk

CANVAS = (2230, 1080)       # khung tham chiếu của CanvasScaler, cùng số với client/src/ui/bag.gd
UI = "Assets/Resources/KiemVu/Prefabs/UINew/"
FONT = "Assets/Resources/Font/UTM Cafeta.ttf"
SHEET = 2048
GAP = 2


class Panel(NamedTuple):
    prefab: str
    logic: tuple = ()
    skip: dict = {}


PANELS = {
    "role_info": Panel(
        UI + "MainGame/RoleInfo/UIRoleInfo.prefab",
        logic=("UIRoleInfo", "UIRoleAvarta", "UIItemBox", "UIRoleInfo_PropertiesTab", "UIRoleInfo_ReputesTab",
               "UIRoleInfo_ReputesTab_ReputeCategory", "UIRoleInfo_ReputesTab_ReputeCategory_Item",
               "UIRoleInfo_TitlesTab", "UIRoleInfo_TitlesTab_Item", "UIRoleInfo_AttributesTab",
               "UIRoleInfo_AttributesTab_PropertyInfo"),
        skip={"UIAnimatedImage": "hiệu ứng cường hóa của ô vật phẩm đã có trong bag_effects.png"},
    ),
}


def font_enabled():
    return os.getenv("PANEL_FONT", "1") != "0"


@lru_cache(None)
def guids():
    rows = git("Client", "grep", "^guid: ", REPOS["Client"], "--", "Assets/Scripts/*.cs.meta", UI + "*.prefab.meta")
    found = {}
    for row in rows.decode().splitlines():
        _, path, guid = row.split(":", 2)
        found[guid.removeprefix("guid: ").strip()] = path.removesuffix(".meta")
    return found


@lru_cache(None)
def bundle(name):
    import UnityPy

    data = read("ClientResources", f"UI_0/Data/Resources/UI/{name}.unity3d")
    return {s.m_Name: s for s in (o.read() for o in UnityPy.load(data).objects if o.type.name == "Sprite")}


def sprite(key):
    folder, name = key.rsplit("/", 1)
    if name not in bundle(folder):
        raise ValueError(f"Bundle {folder} không có sprite {name}")
    return bundle(folder)[name]


def picture(key):
    found = sprite(key)
    image = found.image.convert("RGBA")
    if image.size != (round(found.m_Rect.width), round(found.m_Rect.height)):
        raise ValueError(f"Sprite {key} bị cắt viền trong atlas, chưa hỗ trợ")
    border = found.m_Border                                 # x trái, y dưới, z phải, w trên
    return image, [round(v) for v in (border.x, border.w, border.z, border.y)]


def pack(pictures):
    """Xếp theo hàng, hình cao trước. Viền mỗi hình lặp ra 1 điểm để lọc ảnh không lẫn hình bên cạnh."""
    x = y = GAP
    line = 0
    boxes = {}
    for key, (image, border) in sorted(pictures.items(), key=lambda p: (-p[1][0].height, -p[1][0].width, p[0])):
        if image.width + 2 * GAP > SHEET:
            raise ValueError(f"Sprite {key} rộng hơn {SHEET}")
        if x + image.width + GAP > SHEET:
            x, y, line = GAP, y + line + 2 * GAP, 0
        boxes[key] = [x, y, *image.size] + (border if any(border) else [])
        x += image.width + 2 * GAP
        line = max(line, image.height)
    sheet = Image.new("RGBA", (SHEET, y + line + GAP))
    if sheet.height > 2 * SHEET:
        raise ValueError(f"Ảnh ghép cao {sheet.height}, vượt giới hạn texture của máy yếu")
    for key, box in boxes.items():
        for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1), (0, 0)):
            sheet.paste(pictures[key][0], (box[0] + dx, box[1] + dy))
    return sheet, dict(sorted(boxes.items()))


def convert(name, panel):
    prefab = Prefab(panel.prefab, lambda path: read("Client", path), guids().get)

    def size(key):
        rect = sprite(key).m_Rect
        return rect.width, rect.height

    tree = layout(prefab, CANVAS, size, panel.logic)
    skipped = Counter(what for _, what in prefab.problems if what in panel.skip)
    for what, count in skipped.items():
        print(f"PANEL {name}: bỏ qua {count} {what} ({panel.skip[what]})")
    missing = [f"  {path or '(gốc)'}: {what}" for path, what in prefab.problems if what not in panel.skip]
    if missing:
        raise ValueError(f"{panel.prefab}: {len(missing)} chỗ chưa hỗ trợ\n" + "\n".join(missing))
    sheet, boxes = pack({key: picture(key) for key in sorted(sprites_of(tree))})
    print(f"PANEL {name}: {sum(1 for _ in walk(tree))} node, {len(boxes)} hình, ảnh ghép {sheet.width}x{sheet.height}")
    return sheet, {"prefab": panel.prefab, "sheet": f"panel_{name}", "sprites": boxes, "root": tree}


def build(out):
    data = {"schema": 1, "source": REPOS["Client"], "canvas": CANVAS, "panels": {}}
    for name, panel in PANELS.items():
        sheet, data["panels"][name] = convert(name, panel)
        sheet.save(out / f"panel_{name}.webp", lossless=True, exact=True, method=4)
    (out / "panels.json").write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    if font_enabled():
        (out / "panel_font.ttf").write_bytes(read("Client", FONT))
        print("PANEL kèm font UTM Cafeta")


if __name__ == "__main__":
    target = Path(sys.argv[1] if len(sys.argv) > 1 else "out/panels")
    target.mkdir(parents=True, exist_ok=True)
    build(target)
