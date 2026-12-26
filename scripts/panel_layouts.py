#!/usr/bin/env python3
"""Sinh hình và bố cục các bảng giao diện từ prefab Unity ở commit ghim trong inputs.py.

Thêm một bảng: thêm một dòng vào PANELS rồi chạy

    INPUT_ROOT=... python3 scripts/panel_layouts.py [thư mục ra]

Gặp thành phần chưa hỗ trợ thì script dừng và in đủ danh sách. Khi đó hỗ trợ nó trong unity_prefab.py, hoặc ghi vào
`logic` (script chỉ điều khiển dữ liệu) hay `skip` (cố ý bỏ qua, kèm lý do). Hai cách cho phần client tự vẽ:
`hold` giữ hình và số đo để client dùng làm mẫu nhưng không dựng node, `drop` bỏ hẳn nhánh đó. `places` chỉ giữ chỗ
đặt và kiểu chữ, dùng khi hình đã có trong một ảnh khác của gói.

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
from unity_prefab import Prefab, layout, prune, sprites_of, walk

CANVAS = (2230, 1080)       # khung tham chiếu của CanvasScaler, cùng số với client/src/ui/bag.gd
UI = "Assets/Resources/KiemVu/Prefabs/UINew/"
FONT = "Assets/Resources/Font/UTM Cafeta.ttf"
SHEET = 2048
GAP = 2


class Panel(NamedTuple):
    prefab: str
    logic: tuple = ()
    skip: dict = {}
    hold: tuple = ()
    drop: tuple = ()
    places: tuple = ()
    extra: tuple = ()           # hình mà code Unity tự nạp lúc chạy, không có trong prefab


MAP = "Frame/Tab Panel/Tab Contents/Content - "

SHOP = "Frame/Token Shop Panel/"
# Phần trong của ô vật phẩm đã có item_box.gd vẽ, chỉ giữ nhãn giới hạn mua.
ITEM_BOX = ("Item Type Text", "Unbound Icon", "Lock Icon", "Item Icon", "Enhance Effect - 1", "Enhance Effect - 2",
            "Enhance Effect - 3", "Enhance Effect - 4", "Quantity Text", "Durability Text", "Duration Text",
            "Box Unopened Icon", "Item Used Successfully Effect")

QUEST_AWARDS = "Frame/Task Content/Award Box/Award Items List"
MAIL = "Frame/Stick Items View"
GIFTS = "Frame/Tab Panel/Tab Contents/Tab - "
CELL = {"UIAnimatedImage": "hiệu ứng của ô vật phẩm do item_box.gd vẽ"}

PANELS = {
    "role_info": Panel(
        UI + "MainGame/RoleInfo/UIRoleInfo.prefab",
        logic=("UIRoleInfo", "UIRoleAvarta", "UIItemBox", "UIRoleInfo_PropertiesTab", "UIRoleInfo_ReputesTab",
               "UIRoleInfo_ReputesTab_ReputeCategory", "UIRoleInfo_ReputesTab_ReputeCategory_Item",
               "UIRoleInfo_TitlesTab", "UIRoleInfo_TitlesTab_Item", "UIRoleInfo_AttributesTab",
               "UIRoleInfo_AttributesTab_PropertyInfo"),
        skip={"UIAnimatedImage": "hiệu ứng cường hóa của ô vật phẩm đã có trong bag_effects.png"},
    ),
    "role_points": Panel(
        UI + "MainGame/RoleInfo/UIRoleRemainPoint.prefab",
        logic=("UIRoleRemainPoint", "UIHoverableObject"),
        skip={"thẻ chữ <b>": "dấu + và - trong lời hướng dẫn đã khác màu", "thẻ chữ </b>": "như trên"},
    ),
    # Hình bản đồ, điểm đánh dấu và danh sách địa điểm do local_map.gd, world_map.gd, locations.gd vẽ theo mẫu.
    "local_map": Panel(
        UI + "MainGame/UILocalMap.prefab",
        logic=("UILocalMap", "UILocalMap_LocalMapTab", "UILocalMap_WorldMapTab", "UILocalMap_ColonyMapTab",
               "UILocalMap_CrossServerMapTab", "TMP_InputField"),
        skip={"LayoutElement": "chỉ có ở chữ gợi ý của ô nhập, cha của nó không tự xếp chỗ"},
        hold=("Frame/Scroll View", MAP + "Local Map/Map Scroll View", MAP + "World Map/Map Scroll View",
              MAP + "Colony Map/Map Scroll View", MAP + "CrossServer Map/Map Scroll View",
              MAP + "Colony Map/Right Panel/Guild Colony List/Scroll View"),
        drop=(MAP + "World Map/Map Scroll View/Viewport/Content", MAP + "Colony Map/Map Scroll View/Viewport/Content",
              MAP + "CrossServer Map/Map Scroll View/Viewport/Content", MAP + "Colony Map/Map Info Frame"),
        extra=("MainGame/LocalMap/Right_Icon_Len",),
    ),
    # Hàng tab, lưới món và danh sách gói nạp do token_window.gd nhân bản từ mẫu. Hộp xác nhận mua giữ của tokens.gd.
    "token_shop": Panel(
        UI + "MainGame/UITokenShop.prefab",
        logic=("UITokenShop", "UIMoneyBox", "UIButtonSprite", "UITokenShop_StoreProductBuy"),
        hold=(SHOP + "Top Panel/Scroll View", SHOP + "Items Grid", "Frame/Buy Store Product Panel/Scroll View"),
        drop=("Buy Confirm Frame", *(SHOP + "Items Grid/Item Prefab/UIItemBox/" + name for name in ITEM_BOX)),
        extra=("MainGame/TokenShop/Btn_Prev_Disable", "MainGame/TokenShop/Btn_Next_Disable"),
    ),
    # Ô phần thưởng do quest_window.gd xếp vào một hàng cuộn được, chỉ giữ nền của mẫu.
    "quest_book": Panel(
        UI + "MainGame/UITaskBox.prefab",
        logic=("UITaskBox", "UITaskBox_TaskCategory", "UITaskBox_Task", "UIItemBox"),
        skip=CELL,
        hold=(QUEST_AWARDS,),
        drop=tuple(f"{QUEST_AWARDS}/Award Item Prefab/{name}" for name in ITEM_BOX),
    ),
    # Nội dung thư và hàng đính kèm do mail_window.gd đặt vùng cuộn, vì chiều cao phụ thuộc chữ và số món.
    "mail_box": Panel(
        UI + "MainGame/UIMailBox.prefab",
        logic=("UIMailBox", "UIMailBox_Mail", "UIItemBox"),
        skip=CELL,
        hold=("Frame/Mail Content View", MAIL),
        drop=tuple(f"{MAIL}/Viewport/Content/Item Prefab/{name}" for name in ITEM_BOX),
        extra=("MainGame/MailBox/Background_Thu_hover",),
    ),
    "friend_box": Panel(
        UI + "MainGame/UIFriendBox.prefab",
        logic=("UIFriendBox", "UIFriendBox_PlayerInfo", "UIRoleAvarta", "UIFriendBox_AskToBeFriendFrame",
               "UIFriendBox_AskToBeFriendFrame_PlayerInfo", "UIFriendBox_InteractionBox", "UIHideIfClickedOutSide"),
    ),
    # Khung tin nhắn là rich_text.gd, lưới biểu tượng là ItemList của chat.gd.
    "chat_box": Panel(
        UI + "MainGame/UIChat.prefab",
        logic=("UIChat", "UIRichText", "TMP_InputField", "UIChat_SelectChannelFrame", "UIChat_SelectStickerFrame",
               "UIChat_VoiceChatFrame"),
        skip={"LayoutElement": "chỉ có ở chữ gợi ý của ô nhập, cha của nó không tự xếp chỗ",
              "script guid 6366ee97f6b541449155028b9487355a": "không có thuộc tính nào, nằm trên mẫu tin nhắn"},
        hold=("Frame/Message Box", "Select Sticker Frame/Scroll View"),
        drop=("Select Sticker Frame/Scroll View/Viewport",),
    ),
    # Hình của sáu tab đã có trong recharge.png, daily.png, milestones.png, monthly.png nên chỉ lấy chỗ đặt.
    "welfare": Panel(
        UI + "MainGame/Welfare/UIWelfare.prefab",
        logic=("UIWelfare",),
        skip={"UIFlicker": "chấm báo do activity_hint.gd vẽ",
              "chỗ sửa đè UIImage_MarkAlreadyGotten": "chỉ nối script với dấu Đã Nhận, recharge_rows.gd tự nối"},
        places=tuple(GIFTS + name for name in ("Recharge", "Online", "Seven Day Login", "Series Login", "Level Up",
                                             "Month Card")),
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
    size = round(found.m_Rect.width), round(found.m_Rect.height)
    if image.size != size:                                  # atlas đã cắt viền trong suốt, trả lại cỡ gốc
        offset = found.m_RD.textureRectOffset               # tính từ góc dưới trái
        whole = Image.new("RGBA", size)
        whole.paste(image, (round(offset.x), size[1] - round(offset.y) - image.height))
        image = whole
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
    prune(tree, panel.hold, panel.drop, panel.places)
    # Bố cục tự động trong phần client tự vẽ không ảnh hưởng tới kết quả.
    apart = tuple(path + "/" for path in panel.hold + panel.drop + panel.places)
    problems = [(path, what) for path, what in prefab.problems if not (path + "/").startswith(apart)]
    skipped = Counter(what for _, what in problems if what in panel.skip)
    for what, count in skipped.items():
        print(f"PANEL {name}: bỏ qua {count} {what} ({panel.skip[what]})")
    missing = [f"  {path or '(gốc)'}: {what}" for path, what in problems if what not in panel.skip]
    if missing:
        raise ValueError(f"{panel.prefab}: {len(missing)} chỗ chưa hỗ trợ\n" + "\n".join(missing))
    sheet, boxes = pack({key: picture(key) for key in sorted(sprites_of(tree) | set(panel.extra))})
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
