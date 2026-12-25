"""Đối chiếu từng bundle .unity3d của Client.Resources_001 với gói nội dung Godot.

Mỗi bundle được xếp vào đúng một trạng thái:
  OK         có gói tương ứng, đúng dung lượng và SHA-256
  THIẾU      game có dùng nhưng không có gói, hoặc gói hỏng
  RỖNG       game có dùng nhưng bundle gốc không chứa hình nào
  KHÔNG DÙNG không có cấu hình nào của game gọi tới
  EXTENSION  cấu hình map, được thay bằng dữ liệu của GameServer.Extension
  XEM TAY    giao diện và cấu hình, không chuyển 1-1 nên script không tự kết luận
Trả mã 1 khi có bundle THIẾU.

Với --images, script mở từng hình trong mọi gói đã dựng, in các hình trong suốt hoàn toàn và trả mã 1
khi có hình như vậy.
"""
import argparse
import csv
import hashlib
import json
import re
import sys
import xml.etree.ElementTree as ET
import zipfile
from collections import Counter, defaultdict
from functools import lru_cache
from multiprocessing import Pool
from pathlib import Path

from catalogs import maps
from field_actors import ACTIONS, sources as actors
from inputs import RES, git, read
from layer_packs import sources as layers
from map_packs import DEST, blob, plan
from spell_packs import routes
from visuals import visuals

STATES = ("OK", "THIẾU", "RỖNG", "KHÔNG DÙNG", "EXTENSION", "XEM TAY")


def index(name):
    path = DEST / (name + ".json")
    return json.loads(path.read_bytes()) if path.is_file() else {}


@lru_cache(None)
def intact(digest, size):
    path = DEST / (digest + ".zip")
    if not path.is_file() or path.stat().st_size != size:
        return False
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest() == digest


def good(item):
    return bool(item) and intact(item["sha256"], item["size"])


@lru_cache(None)
def blank(oid):
    import UnityPy

    return not any(o.type.name == "Sprite" for o in UnityPy.load(blob("ClientResources", oid)).objects)


class Report:
    def __init__(self):
        self.found = {}

    def add(self, oid, item, target):
        """Nhiều đường dẫn có thể dùng chung một blob. Một tham chiếu hỏng là đủ để báo thiếu."""
        if good(item):
            row = ("OK", target + " -> " + item["url"])
        elif not item and blank(oid):
            row = ("RỖNG", target + ": bundle gốc không có Sprite")
        else:
            row = ("THIẾU", target)
        if self.found.get(oid, ("OK",))[0] != "THIẾU":
            self.found[oid] = row


def collect(tree):
    """Lấy nội dung game cần từ cùng bảng cấu hình mà các script build dùng."""
    report = Report()
    lower = {path.lower(): oid for path, oid in tree.items()}
    if len(lower) != len(tree):
        raise ValueError("Đường dẫn trùng khi bỏ phân biệt hoa thường")

    table = {}
    for action, folder, direction, oid in layers():
        name = "layers-" + action
        if name not in table:
            table[name] = index(name)
        report.add(oid, table[name].get(folder, {}).get(str(direction)), f'{name}.json["{folder}"]["{direction}"]')

    for motion in ("normalstand1", *ACTIONS):
        name = "units" if motion == "normalstand1" else "units-" + motion
        clips = index(name).get("clips", {})
        for key, oids in actors(motion)[1].items():
            row = clips.get(key, [])
            for i, oid in enumerate(oids):
                if oid:
                    report.add(oid, row[i] if i < len(row) else None, f'{name}.json["clips"]["{key}"][{i}]')

    data = visuals()
    skills = {path.split("/data/", 1)[1]: oid for path, oid in lower.items() if path.startswith("skill_")}
    spells = index("spells")
    for key, action in data["actions"]["ResDatas"].items():
        for phase, i, path in routes(action):
            if path in skills:
                row = spells.get(str(key), {}).get(phase, [])
                report.add(skills[path], row[i] if i < len(row) else None, f'spells.json["{key}"]["{phase}"][{i}]')

    auras = index("auras")
    for key, row in data["effects"].items():
        oid = lower.get("effect_0/data/" + row["EffectBundle"].lower()) if row["EffectBundle"] else None
        if oid:
            report.add(oid, auras.get(str(key), {}).get("item"), f'auras.json["{key}"]')

    previews, music = index("previews"), index("music")
    definitions = maps(ET.fromstring(read("Client", "Assets/config/mapconfig.xml")))
    for key, tiles, _ in plan():
        images = index(str(key)).get("images")
        names = set()
        if good(images):
            with zipfile.ZipFile(DEST / (images["sha256"] + ".zip")) as source:
                names = set(source.namelist())
        for i, oid in enumerate(tiles, 1):
            report.add(oid, images if f"t{i}.webp" in names else {"sha256": "", "size": 0, "url": ""},
                       f'{key}.json["images"] t{i}.webp')
        row = definitions[key]
        folder = row["ImageFolder"].lower()
        oid = lower["map/" + folder.split("/")[-2] + "/data/" + folder + "/minimap.unity3d"]
        report.add(oid, previews.get(str(key)), f'previews.json["{key}"]')
        track = row["MusicBundle"].lower()
        oid = lower["map/" + track.split("/")[-2] + "/data/" + track]
        report.add(oid, music.get(str(key)) or {"sha256": "", "size": 0}, f'music.json["{key}"]')
    return report.found


def audio(path):
    """So tên từng đoạn âm thanh trong bundle với chỉ mục."""
    import UnityPy

    name = path.rsplit("/", 1)[1].removesuffix(".unity3d")
    if name == "LoginMusic":
        return ("OK", 'music.json["login"]') if good(index("music").get("login")) else ("THIẾU", 'music.json["login"]')
    target = {"MonsterActionSetSound": "voices", "BulletSound": "spell-audio", "SkillCastSound": "cast-audio"}.get(name)
    if not target:
        return "XEM TAY", "âm thanh nhân vật nằm trong gói chính world.zip"
    doc = index(target)
    clips = {k.removesuffix(".wav"): v for k, v in (doc if target == "cast-audio" else doc.get("clips", {})).items()}
    wanted = {o.read().m_Name for o in UnityPy.load(read("ClientResources", path)).objects if o.type.name == "AudioClip"}
    lost = sorted(k for k in wanted if not good(clips.get(k)))
    if lost:
        return "THIẾU", target + ".json: " + ", ".join(lost)
    return "OK", f"{target}.json, {len(wanted)} đoạn"


def empty_images(path):
    """Tên các hình trong gói không có điểm ảnh nào thấy được."""
    import io

    from PIL import Image

    from sprite_image import blank as unseen

    with zipfile.ZipFile(path) as pack:
        return path, [name for name in pack.namelist() if name.endswith((".png", ".webp"))
                      and unseen(Image.open(io.BytesIO(pack.read(name))))]


def owners(value, found, trail):
    """Đường dẫn khóa trong chỉ mục của từng gói."""
    if isinstance(value, dict) and "sha256" in value:
        found[value["sha256"]].append("/".join(trail))
    elif isinstance(value, (dict, list)):
        for key, item in value.items() if isinstance(value, dict) else enumerate(value):
            owners(item, found, (*trail, str(key)))


def images():
    found = defaultdict(list)
    for path in sorted(DEST.glob("*.json")):
        if path.stem != "offline":
            owners(json.loads(path.read_bytes()), found, (path.stem,))
    files = [DEST / (sha + ".zip") for sha in sorted(found)]
    bad = 0
    with Pool(2) as pool:
        for path, names in pool.imap_unordered(empty_images, files, chunksize=50):
            for name in names:
                bad += 1
                print(f"TRỐNG {', '.join(found[path.stem][:3])} -> {name}")
    print(f"Đã mở {len(files)} gói: {bad} hình trong suốt hoàn toàn")
    return bool(bad)


def builders():
    """Tên bundle được nhắc tới trong các script build, để gợi ý phần giao diện cần xem tay."""
    text = "\n".join(p.read_text() for p in Path(__file__).parent.glob("*.py")
                     if not p.name.startswith("test_") and p.name != Path(__file__).name)
    return lambda name: re.search(r"[\"'/]" + re.escape(name) + r"(\.unity3d|[\"'])", text) \
        or (re.fullmatch(r"EquipIcon\d", name) and "EquipIcon{i}" in text)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--csv", type=Path, default=Path("out/audit.csv"), help="nơi ghi kết quả từng file")
    parser.add_argument("--find", help="chỉ in các bundle có đường dẫn chứa chuỗi này")
    parser.add_argument("--images", action="store_true", help="tìm hình trong suốt hoàn toàn trong các gói")
    args = parser.parse_args()
    if args.images:
        return images()
    tree = {}
    for line in git("ClientResources", "ls-tree", "-r", "-z", RES).decode().split("\0"):
        if line.endswith(".unity3d"):
            meta, path = line.split("\t")
            tree[path] = meta.split()[-1]
    print(f"Client.Resources_001 tại {RES[:8]}: {len(tree)} bundle. Gói Godot: {DEST.resolve()}", flush=True)
    found = collect(tree)
    mentioned = builders()
    rows = []
    for path, oid in sorted(tree.items()):
        group = re.sub(r"_\d+$", "", path.split("/")[0]).removesuffix(".unity3d")
        if path.startswith("Map/MapConfig"):
            row = "EXTENSION", "Config/MapConfig trong GameServer.Extension"
        elif group == "Sound":
            row = audio(path)
        elif group in ("UI", "Item", "Config") or path.endswith("/DefaultShadow.unity3d"):
            used = mentioned(path.rsplit("/", 1)[-1].removesuffix(".unity3d"))
            row = "XEM TAY", "có script build đọc bundle này" if used else "chưa script build nào đọc bundle này"
        else:
            row = found.get(oid, ("KHÔNG DÙNG", "không có cấu hình nào gọi tới"))
        rows.append((group, path, *row))
    args.csv.parent.mkdir(parents=True, exist_ok=True)
    with args.csv.open("w", newline="", encoding="utf-8-sig") as stream:
        writer = csv.writer(stream)
        writer.writerow(("Nhóm", "Bundle Unity", "Trạng thái", "Gói Godot hoặc lý do"))
        writer.writerows(rows)
    if args.find:
        for _, path, state, note in rows:
            if args.find.lower() in path.lower():
                print(f"{state}\t{path}\n\t{note}")
        return 0
    table = defaultdict(Counter)
    for group, _, state, _ in rows:
        table[group][state] += 1
    print(f"\n{'Nhóm':20}{'Tổng':>8}" + "".join(f"{s:>12}" for s in STATES))
    for group, counts in [*sorted(table.items()), ("TỔNG", Counter(r[2] for r in rows))]:
        print(f"{group:20}{sum(counts.values()):8}" + "".join(f"{counts[s]:12}" for s in STATES))
    for state in ("THIẾU", "RỖNG"):
        bad = [r for r in rows if r[2] == state]
        if bad:
            print(f"\n{state} {len(bad)}:")
            for _, path, _, note in bad[:30]:
                print(f"  {path}\n      {note}")
    print("\nChi tiết từng file:", args.csv.resolve())
    missing = sum(r[2] == "THIẾU" for r in rows)
    print(f"KHÔNG ĐẠT: thiếu {missing} bundle" if missing else "ĐẠT: không thiếu bundle nào game có dùng. Nhóm XEM TAY chưa được kết luận.")
    return bool(missing)


if __name__ == "__main__":
    sys.exit(main())
