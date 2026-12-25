"""Chuyển gói nội dung giữa bản cho CDN (tên băm) và cây thư mục tên dễ đọc để lưu git.

  export  out/regions + out/http/v2  ->  cây thư mục đặt tên theo đường dẫn Unity
  publish cây thư mục                ->  regions/<sha256>.zip, chỉ mục và gói chính cho CDN
  outfit  cây thư mục                ->  ghép lại base/actors.zip từ các lớp nhân vật trong cây

Đổi armor00, helm00, kongshou hoặc danshoujian01 thì phải chạy outfit trước khi commit. publish và
content_sync.py từ chối cây có base/actors.zip cũ hơn các lớp đó.

Trong cây, chỉ mục ghi đường dẫn dễ đọc thay cho url, size và sha256. publish tự tính lại
ba giá trị đó từ file thật, nên khi sửa một gói không phải sửa tay mã băm.
"""
import argparse
import hashlib
import json
import os
import re
import xml.etree.ElementTree as ET
from collections import Counter
from pathlib import Path

from bundled_outfit import stale

PACKS = Path("out/regions")
BASE = Path("out/http/v2")
SOUNDS = {"voices": "monster", "spell-audio": "skill", "cast-audio": "cast"}


def is_item(value):
    return isinstance(value, dict) and value.keys() == {"url", "size", "sha256"}


def replace(value, change, trail=()):
    """Duyệt JSON, đổi từng mục gói bằng change(đường dẫn khóa, mục)."""
    if is_item(value):
        return change(trail, value)
    if isinstance(value, dict):
        return {k: replace(v, change, (*trail, k)) for k, v in value.items()}
    if isinstance(value, list):
        return [replace(v, change, (*trail, i)) for i, v in enumerate(value)]
    return value


def naming(docs):
    """Trả hàm đặt tên cho từng mục, dựa trên cùng bảng cấu hình mà các script build dùng."""
    from catalogs import maps
    from field_actors import ACTIONS, action_name
    from inputs import RES, git, read
    from spell_packs import routes
    from visuals import visuals

    real = {}
    for path in git("ClientResources", "ls-tree", "-r", "-z", "--name-only", RES).decode().split("\0"):
        if "/Data/" in path:
            real[path.split("/Data/", 1)[1].lower()] = path.split("/Data/Resources/", 1)[-1].removesuffix(".unity3d")
    actors = {}
    for row in ET.fromstring(read("Client", "Assets/config/monsteractionset.xml")).findall("Set"):
        actors[row.get("ID")] = row.get("BundleDir").lower(), row.get("Use8Dir", "false").lower() == "true"
    data = visuals()
    skills = {str(k): v for k, v in data["actions"]["ResDatas"].items()}
    states = {str(k): v for k, v in data["effects"].items()}
    areas = maps(ET.fromstring(read("Client", "Assets/config/mapconfig.xml")))
    tracks = Counter(v["sha256"] for k, v in docs["music"].items() if k != "login")
    common = tracks.most_common(1)[0][0]

    def unity(path, top):
        return top + "/" + real[path.lower()].split("/", 1)[1]

    def area(key):
        return areas[int(key)]["ImageFolder"].rstrip("/").split("/")[-2]

    def name(doc, trail, item):
        if doc.startswith("layers-"):
            return f"character/{trail[0]}/{doc[7:]}_{trail[1]}"
        if doc == "units" or doc.startswith("units-"):
            motion = doc[6:] or "normalstand1"
            assert motion == "normalstand1" or motion in ACTIONS
            folder, turns = actors[trail[1]]
            action = action_name(folder, motion + (f"_{trail[2]}" if turns else ""), real)
            return unity(f"{folder}/{action}.unity3d", "monster")
        if doc == "spells":
            [path] = [p for phase, i, p in routes(skills[trail[0]]) if (phase, i) == trail[1:]]
            return unity(path, "skill")
        if doc == "auras":
            return unity(states[trail[0]]["EffectBundle"], "effect")
        if doc in SOUNDS:
            return f"sound/{SOUNDS[doc]}/{trail[-1].removesuffix('.wav')}"
        if doc == "music":
            if trail[0] == "login":
                return "sound/music/login"
            return "sound/music/" + ("default" if item["sha256"] == common else area(trail[0]))
        if doc == "previews":
            return f"map/{area(trail[0])}/preview"
        if doc == "atlas":
            return "map/world"
        if doc.isdigit():
            return f"map/{area(doc)}/images" if trail == ("images",) else f"map/{area(doc)}/grid-{doc}"
        raise ValueError(f"Chưa có cách đặt tên cho {doc} {trail}")

    return name


def link(source, target):
    target.parent.mkdir(parents=True, exist_ok=True)
    try:
        os.link(source, target)
    except OSError:
        target.write_bytes(source.read_bytes())


def digest(path, kind="sha256"):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, kind).hexdigest()


def export(target):
    if target.exists() and any(p.name != ".git" for p in target.iterdir()):
        raise SystemExit(f"{target} không trống")
    docs = {p.stem: json.loads(p.read_bytes()) for p in PACKS.glob("*.json") if p.stem != "offline"}
    name = naming(docs)
    placed, folded = {}, {}

    for key, doc in sorted(docs.items()):
        def change(trail, item):
            path = name(key, trail, item) + ".zip"
            if not re.fullmatch(r"[\w./ -]+", path) or ".." in path:
                raise ValueError(f"Tên không hợp lệ: {path}")
            if folded.setdefault(path.lower(), path) != path:
                raise ValueError(f"Hai tên chỉ khác hoa thường: {path}")
            if placed.setdefault(path, item["sha256"]) != item["sha256"]:
                raise ValueError(f"Hai nội dung khác nhau cùng tên {path}")
            return path

        text = json.dumps(replace(doc, change), ensure_ascii=False, indent=1)
        path = target / "index" / (("map/" if key.isdigit() else "") + key + ".json")
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text + "\n", encoding="utf8")
    for path, sha in placed.items():
        source = PACKS / (sha + ".zip")
        if digest(source) != sha:
            raise ValueError(f"Gói hỏng: {source}")
        link(source, target / path)
    for source in BASE.iterdir():
        link(source, target / "base" / source.name)
    print("PASS", len(docs), "chỉ mục", len(placed), "gói", len(set(placed.values())), "nội dung khác nhau")


def indexes(files, packs, entry):
    """Dựng chỉ mục cho CDN từ index/*.json. entry(tên gói) trả (sha256, dung lượng)."""
    used, areas, docs = set(), [], {}

    def fill(value):
        if isinstance(value, str) and value.endswith(".zip"):
            used.add(value)
            sha, size = entry(value)
            return {"url": f"regions/{sha}.zip", "size": size, "sha256": sha}
        if isinstance(value, dict):
            return {k: fill(v) for k, v in value.items()}
        return [fill(v) for v in value] if isinstance(value, list) else value

    for path, data in sorted(files.items()):
        path = Path(path)
        docs[path.stem] = fill(json.loads(data))
        if path.parent.name == "map":
            areas.append(docs[path.stem])
    docs["offline"] = sorted(areas, key=lambda doc: doc["map"])
    spare = set(packs) - used
    if spare:
        raise SystemExit(f"{len(spare)} gói không có trong chỉ mục: {sorted(spare)[:5]}")
    return docs


def write_indexes(docs, regions):
    for key, doc in docs.items():
        (regions / (key + ".json")).write_text(json.dumps(doc, separators=(",", ":")), encoding="utf8")


def write_catalog(base, target):
    """Ghi catalog.json với mã băm thật và đặt các gói chính cạnh nó."""
    catalog = json.loads((base / "catalog.json").read_bytes())
    for row in (catalog["loading"], *catalog["packs"].values()):
        path = base / row["url"]
        row.update({k: digest(path, k) for k in ("sha256", "md5") if k in row}, size=path.stat().st_size)
        if path != target / row["url"]:
            link(path, target / row["url"])
    (target / "catalog.json").write_text(json.dumps(catalog, sort_keys=True, indent=2))


def outfit(source):
    """Ghép lại base/actors.zip. Ghi file mới rồi mới thay, vì file cũ có thể là liên kết cứng."""
    from bundled_outfit import build

    rules = json.loads((source / "index/layers.json").read_bytes())["order"]
    data = build(lambda name: (source / name).read_bytes(), rules)
    path = source / "base/actors.zip"
    part = path.with_suffix(".part")
    part.write_bytes(data)
    part.replace(path)
    write_catalog(source / "base", source / "base")
    print("PASS", path, len(data), "byte", hashlib.sha256(data).hexdigest())


def check_outfit(actors, sha):
    """Báo lỗi khi áo ghép sẵn khác áo ở các lớp tải riêng. sha(tên gói) trả SHA-256."""
    changed = stale(actors, sha)
    if changed is None:
        print("CHÚ Ý: base/actors.zip chưa có sources.json nên không kiểm được áo mặc định. "
              "Chạy content_tree.py outfit để ghép lại.")
    elif changed:
        raise SystemExit(f"base/actors.zip cũ hơn {len(changed)} gói lớp nhân vật, áo sẽ đổi hình giữa chừng: "
                         f"{changed[:3]}. Chạy content_tree.py outfit rồi commit lại.")


def publish(source, target):
    if target.exists() and any(target.iterdir()):
        raise SystemExit(f"{target} không trống")
    regions = target / "regions"
    regions.mkdir(parents=True)
    known = {}

    def entry(value):
        if value not in known:
            path = source / value
            sha = digest(path)
            known[value] = sha, path.stat().st_size
            if not (regions / (sha + ".zip")).exists():
                link(path, regions / (sha + ".zip"))
        return known[value]

    files = {p.relative_to(source).as_posix(): p.read_bytes() for p in (source / "index").rglob("*.json")}
    packs = {p.relative_to(source).as_posix() for p in source.rglob("*.zip")
             if p.relative_to(source).parts[0] not in ("base", ".git")}
    if (source / "base/actors.zip").exists():
        check_outfit(source / "base/actors.zip", lambda name: entry(name)[0])
    docs = indexes(files, packs, entry)
    write_indexes(docs, regions)
    write_catalog(source / "base", target)
    print("PASS", len(docs), "chỉ mục", len(known), "tên", len({v[0] for v in known.values()}), "gói")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("export").add_argument("target", type=Path)
    command = commands.add_parser("publish")
    command.add_argument("source", type=Path)
    command.add_argument("target", type=Path)
    commands.add_parser("outfit").add_argument("source", type=Path)
    args = parser.parse_args()
    if args.command == "export":
        export(args.target)
    elif args.command == "outfit":
        outfit(args.source)
    else:
        publish(args.source, args.target)
