#!/usr/bin/env python3
"""Chụp bảng dựng từ prefab, đặt cạnh ảnh chụp client Unity và đo độ lệch của từng khung, ô.

    python3 scripts/panel_compare.py --reference anh-unity.png [--pack out/http/v2/world.zip] [--panel role_info]

Cần Godot (biến G) và màn hình. Script mở một cửa sổ Godot trong vài giây. Kết quả nằm trong out/panel-compare và chỉ
để xem ở máy: ảnh chứa hình của game, không đưa lên repo công khai.
"""
import argparse
import json
import os
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageStat

ROOT = Path(__file__).resolve().parent.parent
SCREENS = {"fold": (2504, 2256), "tablet": (1920, 1200)}
INFO = "Frame/Role Info/"
EQUIP = "Frame/Role Equip Info/Equip Info/"
TAB = "Frame/Right Tab Panel/Contents/UIRoleInfo_Properties/"
LEFT, RIGHT = TAB + "Properties/Left Side/", TAB + "Properties/Right Side/"
# Chữ mẫu theo nhân vật trong ảnh Unity. `skip` là chỗ ảnh Unity có vật phẩm hoặc hình nhân vật nên không so được.
SAMPLES = {"role_info": {
    "frame": "Frame",
    "write": {
        INFO + "Role Name/Background/Name Text": "Tst8d72ba10",
        INFO + "Role Level/Background/Level Text": "12",
        INFO + "Role PK Value/Background/PK Value Text": "0",
        INFO + "Role Pelf Honor Point/Background/Pelf Honor Point Text": "0",
        INFO + "Role Faction/Background/Faction Text": "Thiên Vương",
        INFO + "Role Elemental/Background/Elemental Text": "Kim",
        INFO + "Role Famous Point/Background/Famous Point Text": "0",
        INFO + "Role World Honor Point/Background/World Honor Point Text": "0",
        TAB + "Remain Point Box/Remain Point Text": "110",
        TAB + "Base Attributes/HP Box/HP Bar/HP Text": "350/350",
        TAB + "Base Attributes/MP Box/MP Bar/MP Text": "101/101",
        TAB + "Base Attributes/Vitality Box/Vitality Bar/Vitality Text": "500/500",
        TAB + "Base Attributes/Energy and Potential Box/Energy Box/Input Background/Energy Text": "0",
        TAB + "Base Attributes/Energy and Potential Box/Potential Box/Input Background/Potential Text": "0",
        LEFT + "Damage Box/Image/Damage Text": "28",
        LEFT + "Crit Atk Box/Image/Crit Atk Text": "0",
        LEFT + "Move Speed Box/Image/Move Speed Text": "12",
        LEFT + "Atk Speed Box/Image/Atk Speed Text": "0",
        LEFT + "Hit Box/Image/Hit Text": "200",
        LEFT + "Dodge Box/Image/Dodge Text": "54",
        RIGHT + "Physical Def Box/Image/Physical Def Text": "0",
        RIGHT + "Poison Res Box/Image/Poison Res Text": "4",
        RIGHT + "Lightning Res Box/Image/Lightning Res Text": "0",
        RIGHT + "Ice Res Box/Image/Ice Res Text": "0",
        RIGHT + "Fire Res Box/Image/Fire Res Text": "0",
    },
    # Phần của ô vật phẩm mà UIItemBox.cs ẩn khi ô trống.
    "hide": [EQUIP + "Equip */" + name for name in
             ("Unbound Icon", "Lock Icon", "Quantity Text", "Durability Text", "Duration Text",
              "Item Used Successfully Effect")],
    "measure": {
        "khung bảng": "Frame",
        "ảnh đại diện": "Frame/Avarta Box",
        "nút X": "Frame/Button Close/Background",
        "ô Tên": INFO + "Role Name/Background",
        "ô Cấp": INFO + "Role Level/Background",
        "ô N. hành": INFO + "Role Elemental/Background",
        "ô Võ lâm": INFO + "Role World Honor Point/Background",
        "ô Mũ": EQUIP + "Equip Hat",
        "ô khóa": EQUIP + "Equip Unopened",
        "ô Liên": EQUIP + "Equip Necklace",
        "ô Ngựa": EQUIP + "Equip Horse",
        "ô Mật tịch": EQUIP + "Equip Book",
        "nền nhân vật": EQUIP + "Role Preview Background",
        "nút Dự phòng": EQUIP + "Toggle Reserved Set",
        "nút Đổi trang bị": EQUIP + "Button Change Set",
        "tab Nhân Vật": "Frame/Tab Header/Tab - Equip",
        "tab Thuộc Tính": "Frame/Tab Header/Tab - Title",
        "nút +": TAB + "Remain Point Box/Button Open Role Remain Point Frame/Background",
        "thanh Sinh lực": TAB + "Base Attributes/HP Box/HP Bar",
        "thanh Thể lực": TAB + "Base Attributes/Vitality Box/Vitality Bar",
        "ô Hoạt lực": TAB + "Base Attributes/Energy and Potential Box/Potential Box/Input Background",
        "ô Lực tay": LEFT + "Damage Box/Image",
        "ô Né tránh": LEFT + "Dodge Box/Image",
        "ô Vật phòng": RIGHT + "Physical Def Box/Image",
        "ô Hỏa phòng": RIGHT + "Fire Res Box/Image",
    },
}}


def shift(ours, theirs, box, zoom=4, reach=5):
    """Độ lệch (dx, dy) tính bằng điểm ảnh của ảnh Unity để phần quanh `box` khớp nhất, và mức khác nhau còn lại.

    Chỉ so dải viền quanh khung vì ruột khung có thể chứa dữ liệu khác nhau.
    """
    pad = 3
    x0, y0 = round(box[0]) - pad, round(box[1]) - pad
    x1, y1 = round(box[0] + box[2]) + pad, round(box[1] + box[3]) + pad
    size = ((x1 - x0) * zoom, (y1 - y0) * zoom)
    ours = ours.crop((x0, y0, x1, y1)).resize(size, Image.Resampling.BICUBIC)
    m = reach
    theirs = theirs.crop((x0 - m, y0 - m, x1 + m, y1 + m)).resize(
        (size[0] + 2 * m * zoom, size[1] + 2 * m * zoom), Image.Resampling.BICUBIC)
    mask = Image.new("L", size, 255)
    band = 3 * pad * zoom
    if size[0] > 3 * band and size[1] > 3 * band:
        ImageDraw.Draw(mask).rectangle((band, band, size[0] - band, size[1] - band), fill=0)

    def differ(dx, dy):
        part = theirs.crop((m * zoom + dx, m * zoom + dy, m * zoom + dx + size[0], m * zoom + dy + size[1]))
        delta = ImageChops.difference(ours, part)
        base = ImageStat.Stat(delta, mask)
        return base.stddev[0] + base.mean[0]

    best = min(((differ(dx, dy), dx, dy) for dx in range(-m * zoom, m * zoom + 1, 2)
                for dy in range(-m * zoom, m * zoom + 1, 2)))
    best = min((differ(best[1] + dx, best[2] + dy), best[1] + dx, best[2] + dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1))
    return best[1] / zoom, best[2] / zoom, best[0]


def side_by_side(reference, box, shot, target):
    """Cắt khung bảng ở hai ảnh, đưa về cùng chiều cao rồi ghép."""
    height = 1080
    pieces = []
    for image, area in ((reference, box), (shot[0], shot[1])):
        margin = area[3] * 0.03
        part = image.crop([round(v) for v in (area[0] - margin, area[1] - margin, area[0] + area[2] * 1.075 + margin,
                                              area[1] + area[3] + margin)])
        pieces.append(part.resize((round(part.width * height / part.height), height), Image.Resampling.LANCZOS))
    sheet = Image.new("RGB", (sum(p.width for p in pieces) + 20, height), "white")
    sheet.paste(pieces[0], (0, 0))
    sheet.paste(pieces[1], (pieces[0].width + 20, 0))
    sheet.save(target)


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--reference", type=Path, required=True)
    parser.add_argument("--pack", type=Path, default=ROOT / "out/http/v2/world.zip")
    parser.add_argument("--panel", default="role_info", choices=SAMPLES)
    parser.add_argument("--out", type=Path, default=ROOT / "out/panel-compare")
    args = parser.parse_args()
    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=True)
    sample = SAMPLES[args.panel]
    reference = Image.open(args.reference).convert("RGB")
    import zipfile
    with zipfile.ZipFile(args.pack) as pack:
        fonts = {"font-du-phong": False} | ({"font-unity": True} if "panel_font.ttf" in pack.namelist() else {})
    sizes = {"nhu-unity": reference.size, **SCREENS}
    shots = {f"{name}-{font}": {"size": size, "font": use, "file": str(out / f"{name}-{font}.png")}
             for name, size in sizes.items() for font, use in fonts.items()}
    job = {"panel": args.panel, "shots": list(shots.values()), "write": sample["write"], "hide": sample["hide"],
           "rects": str(out / "rects.json")}
    (out / "job.json").write_text(json.dumps(job, ensure_ascii=False))
    result = subprocess.run([os.environ["G"], "--path", str(ROOT / "client"), "--script", str(ROOT / "scripts/panel_capture.gd"),
                             "--resolution", "320x180", "--", str(args.pack.resolve()), str(out / "job.json")],
                            capture_output=True, text=True, timeout=120)
    if "PASS captured" not in result.stdout or "ERROR" in result.stdout + result.stderr:
        sys.exit(result.stdout + result.stderr)
    rects = json.loads((out / "rects.json").read_text())
    same = shots[f"nhu-unity-{list(fonts)[-1]}"]["file"]
    box = rects[same][sample["frame"]]
    for name, shot in shots.items():
        side_by_side(reference, box, (Image.open(shot["file"]).convert("RGB"), rects[shot["file"]][sample["frame"]]),
                     out / f"so-sanh-{name}.png")
    ours, theirs = Image.open(same).convert("L"), reference.convert("L")
    unit = rects[same][sample["frame"]][2] / 1588
    worst = 0
    print("phần | lệch x | lệch y (điểm ảnh Unity) | lệch theo đơn vị prefab | khác biệt còn lại")
    for label, path in sample["measure"].items():
        dx, dy, rest = shift(ours, theirs, rects[same][path])
        worst = max(worst, abs(dx), abs(dy))
        print(f"{label} | {dx:+.2f} | {dy:+.2f} | {dx / unit:+.1f}, {dy / unit:+.1f} | {rest:.1f}")
    print(f"LỆCH LỚN NHẤT {worst:.2f} điểm ảnh ở ảnh {reference.width}x{reference.height}. Ảnh: {out}")


if __name__ == "__main__":
    main()
