"""Giữ bộ áo mặc định trong actors.zip khớp với các lớp nhân vật tải riêng.

Client vẽ nhân vật mặc armor00 và helm00 bằng tấm ghép sẵn trong actors.zip. Khi đổi sang động tác
hoặc trang bị khác thì client ghép từ character/<phái tính>/... Hai nguồn lệch nhau thì áo đổi hình
giữa chừng, nên actors.zip phải được ghép lại mỗi khi các lớp đó đổi.

actors.zip có thêm sources.json ghi SHA-256 của từng gói lớp đã dùng, để kiểm được mà không cần
mở hình.
"""
import hashlib
import io
import json
import zipfile

from inputs import ACTIONS

RECORD = "sources.json"
FIRST = {"Male": "", "Female": "Female-"}


def names(action, weapon, sex, direction):
    return [f"character/{sex}/{part}/{action}_{direction}.zip"
            for part in ("Armor/armor00", "Helm/helm00", "Weapon/" + weapon)]


def used():
    """Mọi gói lớp mà actors.zip dùng."""
    return [name for sex in FIRST for action, weapon, _ in ACTIONS for d in range(8)
            for name in names(action, weapon, sex, d)]


def order(rules, action, frame, direction, part):
    """Vị trí vẽ của một phần. Giống body_sets.position nhưng đọc khóa chữ của index/layers.json."""
    for row in (rules.get(action, {}).get("Layers", {}).get(str(frame & 255)),
                rules.get(action, {}).get("Dirs", {}).get(str(direction & 255)),
                rules.get("DEFAULT", {}).get("Dirs", {}).get(str(direction & 255))):
        if row is not None and part in row:
            return row.index(part)
    raise ValueError(f"Không biết thứ tự vẽ của phần {part} trong {action}")


def poses(read, rules, action, weapon, sex):
    """Trả danh sách khung, mỗi khung là các (hình, vị trí, thứ tự vẽ) từ dưới lên."""
    from PIL import Image

    frames = {}
    for direction in range(8):
        for name in names(action, weapon, sex, direction):
            with zipfile.ZipFile(io.BytesIO(read(name))) as pack:
                sheet = Image.open(io.BytesIO(pack.read("clip.png"))).convert("RGBA")
                for frame, part, x, y, w, h, left, top in json.loads(pack.read("parts.json")):
                    frames.setdefault(frame, {})[part] = sheet.crop((x, y, x + w, y + h)), (left, top)
    if not frames or len(frames) % 8 or sorted(frames) != list(range(len(frames))):
        raise ValueError(f"{sex} {action}: số khung không chia đều cho 8 hướng")
    stacks = []
    for i in range(len(frames)):
        turn = i // (len(frames) // 8)
        rank = {part: order(rules, action, i, turn, part) for part in frames[i]}
        stacks.append([(*frames[i][part], rank[part]) for part in sorted(rank, key=rank.get)])
    return stacks


def sheet(stacks):
    """Xếp mọi hình vào một tấm. Trả (tấm, vị trí từng hình, thứ tự vẽ)."""
    from PIL import Image

    atlas = Image.new("RGBA", (2048, 4096))
    u = v = 2
    line = 0
    meta, layers = [], []
    for frame in stacks:
        row, ranks = [], []
        for image, (left, top), rank in frame:
            box = image.getchannel("A").getbbox()
            if not box:
                continue
            image = image.crop(box)
            if u + image.width + 2 > atlas.width:
                u, v, line = 2, v + line + 4, 0
            if v + image.height + 2 >= atlas.height:
                raise ValueError("Bộ áo mặc định không vừa một tấm 2048x4096")
            atlas.paste(image, (u, v))
            row.append([u, v, *image.size, left + box[0], top + box[1]])
            ranks.append(rank)
            u += image.width + 4
            line = max(line, image.height)
        if not row:
            raise ValueError("Có khung không có hình nào")
        meta.append(row)
        layers.append(ranks)
    return atlas.crop((0, 0, 2048, v + line + 2)), meta, layers


def build(read, rules):
    """read(tên gói) trả nội dung gói lớp. Trả nội dung actors.zip mới."""
    files, index = {}, {}
    for sex, prefix in FIRST.items():
        for action, weapon, period in ACTIONS:
            stacks = poses(read, rules[sex], action, weapon, sex)
            atlas, meta, layers = sheet(stacks)
            index[prefix + action] = {"period": period, "count": len(stacks) // 8, "poses": meta, "layers": layers}
            stream = io.BytesIO()
            atlas.save(stream, "PNG")
            files[prefix + action + ".png"] = stream.getvalue()
    files["index.json"] = json.dumps(index, separators=(",", ":")).encode()
    record = {name: hashlib.sha256(read(name)).hexdigest() for name in used()}
    files[RECORD] = json.dumps(record, indent=1, sort_keys=True).encode()
    result = io.BytesIO()
    with zipfile.ZipFile(result, "w") as pack:
        for name, data in sorted(files.items()):
            pack.writestr(zipfile.ZipInfo(name), data, compress_type=zipfile.ZIP_DEFLATED)
    return result.getvalue()


def stale(actors, sha):
    """Các gói lớp đã đổi sau khi ghép actors.zip. sha(tên gói) trả SHA-256 hiện tại.

    Trả None khi actors.zip được ghép trước khi có sources.json nên không kiểm được.
    """
    with zipfile.ZipFile(actors) as pack:
        if RECORD not in pack.namelist():
            return None
        record = json.loads(pack.read(RECORD))
    return sorted(name for name in used() if record.get(name) != sha(name))
