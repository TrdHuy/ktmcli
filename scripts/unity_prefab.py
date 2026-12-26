"""Đọc prefab UI của Unity thành cây node có bố cục đã tính, dùng chung cho mọi bảng.

    prefab = Prefab(path, read, find)      gộp prefab con, áp các chỗ sửa đè
    tree = layout(prefab, canvas, sprite_size, logic)
    prefab.problems                        thành phần chưa hỗ trợ, bên gọi phải xử lý

`read(path)` trả nội dung file, `find(guid)` trả đường dẫn của tài nguyên có guid đó hoặc None. Module này không
đọc đĩa hay Git, nên test chạy được với prefab tự viết. Mọi rect trong kết quả dùng gốc trên trái, trục y hướng
xuống như Godot.
"""
import copy
import math
import re
from pathlib import PurePosixPath

import yaml

LOADER = getattr(yaml, "CBaseLoader", yaml.BaseLoader)     # giữ mọi giá trị là chuỗi, không đoán kiểu
HEADER = re.compile(r"^--- !u!(\d+) &(-?\d+)( stripped)?[ \t]*\r?$", re.M)

# Script nằm trong package của Unity nên repo không có file .meta để tra.
PACKAGES = {
    "fe87c0e1cc204ed48ad3b37840f39efc": "Image",
    "1344c3c82d62a2a41a3576d8abb8e3ea": "RawImage",
    "f4688fdb7df04437aeb418b961361dc5": "TextMeshProUGUI",
    "4e29b1a8efbd4b44bb3f3716e73f07ff": "Button",
    "9085046f02f69544eb97fd06b6048fe2": "Toggle",
    "2fafe2cfe61f6974895a912c3755e8f1": "ToggleGroup",
    "67db9e8f0e2ae9c40bc1e2b64352a6b4": "Slider",
    "1aa08ab6e0800fa44ae55d278d1423e3": "ScrollRect",
    "3312d7739989d2b4e91e6319e9a96d76": "RectMask2D",
    "30649d3a9faa99c48a7b1166b86bf2a0": "HorizontalLayoutGroup",
    "59f8146938fff824cb5fd77236b75775": "VerticalLayoutGroup",
    "8a8695521f0d02e499659fee002a26c2": "GridLayoutGroup",
    "3245ec927659c4140ac4f8d17403cc18": "ContentSizeFitter",
    # Chỉ để báo tên, chưa hỗ trợ.
    "31a19414c41e5ae4aae2af33fee712f6": "Mask",
    "306cc8c2b49d7114eaa3623786fc2126": "LayoutElement",
    "5f7201a12d95ffc409449d95f23cf332": "Text",
    "2a4db7a114972834c8e4117be1d82ba3": "Scrollbar",
    "e19747de3f5aca642ab2be37e372fb86": "Outline",
    "cfabb0440166ab443bba8876756fdfa9": "Shadow",
    "2da0c512f12947e489f739169773d7ca": "TMP_InputField",
}
GROUPS = ("HorizontalLayoutGroup", "VerticalLayoutGroup", "GridLayoutGroup")
SUPPORTED = {*GROUPS, "Image", "RawImage", "TextMeshProUGUI", "Button", "Toggle", "ToggleGroup", "Slider", "ScrollRect",
             "RectMask2D", "ContentSizeFitter", "SpriteFromAssetBundle", "UIToggleSprite", "UIButtonSprite", "UITabPanel"}
INERT = {"RectTransform", "CanvasRenderer"}
# Tên màu có sẵn của TextMesh Pro.
COLORS = {"red": "ff0000", "lightblue": "add8e6", "blue": "0000ff", "grey": "808080", "black": "000000",
          "green": "00ff00", "white": "ffffff", "orange": "ff8000", "purple": "a020f0", "yellow": "ffeb04"}
STYLES = {1: "bold", 2: "italic", 4: "underline", 16: "upper"}


class PrefabError(ValueError):
    pass


def reference(value):
    """fileID của tham chiếu nội bộ, None nếu trống hoặc trỏ ra tài nguyên khác."""
    if isinstance(value, dict) and value.get("fileID", "0") != "0" and "guid" not in value:
        return value["fileID"]
    return None


def number(value):
    result = float(value)
    if not math.isfinite(result):
        raise PrefabError(f"Số không hợp lệ: {value}")
    return result


def pair(value):
    return [number(value["x"]), number(value["y"])]


def color(value):
    return [round(number(value[c]), 4) for c in "rgba"]


def flag(value):
    return value not in ("0", "", None)


def sprite_key(bundle, name):
    """Khóa của một hình: đường dẫn bundle không đuôi, rồi tên sprite. Rỗng khi trạng thái đó không có hình."""
    return name and f"{bundle.removesuffix('.unity3d')}/{name}"


class Prefab:
    """Các object của một prefab sau khi gộp prefab con. `objects[id]` là {"kind", "data"}."""

    def __init__(self, path, read, find, parents=()):
        if path in parents:
            raise PrefabError("Prefab lồng vòng: " + " > ".join((*parents, path)))
        self.path, self.read, self.find = path, read, find
        self.objects, self.alias, self.problems = {}, {}, []
        text = read(path)
        if isinstance(text, bytes):
            text = text.decode("utf-8-sig")
        marks = list(HEADER.finditer(text))
        if not marks:
            raise PrefabError(f"{path}: không phải prefab YAML của Unity")
        stripped, instances = [], []
        for mark, end in zip(marks, [m.start() for m in marks[1:]] + [len(text)]):
            body = yaml.load(text[mark.end():end], Loader=LOADER)
            [(kind, data)] = body.items()
            if mark[3]:
                stripped.append((mark[2], data))
            elif kind == "PrefabInstance":
                instances.append((mark[2], data))
            else:
                self.objects[mark[2]] = {"kind": kind, "data": data}
        for key, data in instances:
            self.nest(key, data, (*parents, path))
        for key, data in stripped:
            source, instance = data["m_CorrespondingSourceObject"]["fileID"], data["m_PrefabInstance"]["fileID"]
            self.alias[key] = self.resolve(f"{instance}:{source}")

    def resolve(self, key):
        while key in self.alias:
            key = self.alias[key]
        return key

    def get(self, value):
        """Object mà một tham chiếu nội bộ trỏ tới, hoặc None."""
        key = self.resolve(reference(value))
        return self.objects.get(key) and key

    def report(self, where, what):
        if (where, what) not in self.problems:
            self.problems.append((where, what))

    def nest(self, instance, data, parents):
        guid = data["m_SourcePrefab"]["guid"]
        path = self.find(guid)
        if not path:
            raise PrefabError(f"{self.path}: không tìm thấy prefab con có guid {guid}")
        child = Prefab(path, self.read, self.find, parents)
        self.problems += child.problems
        change = data["m_Modification"]
        for row in change["m_Modifications"]:
            target = child.resolve(row["target"]["fileID"])
            # Unity bỏ qua chỗ sửa đè trỏ tới object đã bị xóa khỏi prefab gốc.
            if target in child.objects:
                try:
                    override(child.objects[target]["data"], row)
                except (KeyError, IndexError, TypeError, ValueError):
                    self.report(path, f"chỗ sửa đè {row['propertyPath']}")
        for row in change.get("m_RemovedComponents") or []:
            child.objects.pop(child.resolve(row["fileID"]), None)
        for name in ("m_RemovedGameObjects", "m_AddedGameObjects", "m_AddedComponents"):
            if change.get(name):
                self.report(path, name)

        def rename(value):
            if isinstance(value, list):
                return [rename(v) for v in value]
            if isinstance(value, dict):
                if reference(value):
                    return {**value, "fileID": f"{instance}:{value['fileID']}"}
                return {k: rename(v) for k, v in value.items()}
            return value

        for key, item in child.objects.items():
            item = {"kind": item["kind"], "data": rename(item["data"])}
            if "m_Father" in item["data"] and not reference(item["data"]["m_Father"]):
                item["data"]["m_Father"] = change["m_TransformParent"]
            self.objects[f"{instance}:{key}"] = item
        for key, target in child.alias.items():
            self.alias[f"{instance}:{key}"] = f"{instance}:{target}"

    def script(self, item):
        """Tên lớp của một component."""
        if item["kind"] != "MonoBehaviour":
            return item["kind"]
        guid = item["data"]["m_Script"].get("guid", "")
        path = self.find(guid)
        return PurePosixPath(path).stem if path else PACKAGES.get(guid, f"script guid {guid}")


def override(data, row):
    """Áp một dòng m_Modifications, ví dụ m_AnchorMin.x hay m_Items.Array.data[2].m_Name."""
    steps = re.findall(r"Array\.data\[(\d+)\]|([^.]+(?:\.size)?)", re.sub(r"\.Array\.size$", ".Array/size", row["propertyPath"]))
    steps = [int(index) if index else name for index, name in steps]
    if steps[-1] == "Array/size":
        items = data
        for step in steps[:-1]:
            items = items[step]
        size = int(row["value"])
        while len(items) < size:
            items.append(copy.deepcopy(items[-1]))
        del items[size:]
        return
    for step in steps[:-1]:
        data = data[step]
    old = data[steps[-1]]
    data[steps[-1]] = row["objectReference"] if isinstance(old, dict) and "fileID" in old else row["value"]


def rich_text(value, base):
    """Tách chuỗi TextMesh Pro thành các đoạn (chữ, màu) và danh sách thẻ chưa hỗ trợ."""
    runs, stack, unknown = [], [base], []
    for part in re.split(r"(</?[a-zA-Z#][^<>]*>)", value):
        if not part:
            continue
        tag = part[1:-1].strip().lower() if part[0] == "<" and part[-1] == ">" else None
        if tag and (tag.startswith("color=") or tag.startswith("#")):
            name = tag.removeprefix("color=").strip("\"'")
            code = COLORS.get(name, name.lstrip("#"))
            if len(code) in (3, 4):
                code = "".join(c * 2 for c in code)
            if re.fullmatch(r"[0-9a-f]{6}(?:[0-9a-f]{2})?", code):
                tint = [round(int(code[i:i + 2], 16) / 255, 4) for i in range(0, len(code), 2)]
                stack.append(tint if len(tint) == 4 else tint + [base[3]])
                continue
            unknown.append(part)
        elif tag == "/color":
            if len(stack) > 1:
                stack.pop()
        elif tag in ("br", "br/"):
            runs.append(["\n", stack[-1]])
        elif tag and re.match(r"/?[a-z]", tag):
            unknown.append(part)
        else:
            runs.append([part, stack[-1]])
    merged = []
    for text, tint in runs:
        if merged and merged[-1][1] == tint:
            merged[-1][0] += text
        else:
            merged.append([text, tint])
    return merged, unknown


def control_characters(value):
    """Chữ gõ trong Inspector có thể chứa \\n, \\t, \\u1234 dạng thô mà TextMesh Pro tự đổi."""
    return re.sub(r"\\(?:([nrtv\\])|u([0-9a-fA-F]{4})|U([0-9a-fA-F]{8}))",
                  lambda m: {"n": "\n", "r": "\r", "t": "\t", "v": "\v", "\\": "\\"}[m[1]] if m[1]
                  else chr(int(m[2] or m[3], 16)), value)


class Node:
    def __init__(self, prefab, key, parent, path):
        data = prefab.objects[key]["data"]
        self.key, self.parent, self.path = key, parent, path
        self.object = prefab.get(data["m_GameObject"])
        info = prefab.objects[self.object]["data"]
        self.name, self.active = info["m_Name"], flag(info["m_IsActive"])
        self.low, self.high = pair(data["m_AnchorMin"]), pair(data["m_AnchorMax"])
        self.offset, self.delta, self.pivot = (pair(data[k]) for k in ("m_AnchoredPosition", "m_SizeDelta", "m_Pivot"))
        self.parts, self.children, self.driven = {}, [], False
        self.sums = [(0, 0, 0), (0, 0, 0)]                  # (nhỏ nhất, mong muốn, co giãn) của layout group
        turn, scale = data["m_LocalRotation"], data["m_LocalScale"]
        if any(abs(number(turn[c])) > 1e-5 for c in "xyz"):
            prefab.report(path, "RectTransform xoay")
        if any(abs(number(scale[c]) - 1) > 1e-5 for c in "xy"):
            prefab.report(path, "RectTransform có scale khác 1")

    def size(self, axis):
        return (self.high[axis] - self.low[axis]) * self.parent.size(axis) + self.delta[axis]

    def rect(self):
        """[trái, trên, rộng, cao] trong node cha, trục y hướng xuống."""
        out = []
        for axis in (0, 1):
            whole, size = self.parent.size(axis), self.size(axis)
            anchor = self.low[axis] + (self.high[axis] - self.low[axis]) * self.pivot[axis]
            start = anchor * whole + self.offset[axis] - self.pivot[axis] * size
            out.append((start if axis == 0 else whole - start - size, size))
        return [out[0][0], out[1][0], out[0][1], out[1][1]]

    def place(self, axis, position, size=None):
        """Như LayoutGroup.SetChildAlongAxis: neo về góc trên trái rồi đặt vị trí."""
        self.driven = True
        self.low[axis] = self.high[axis] = axis             # góc trên trái là (0, 1)
        if size is not None:
            self.delta[axis] = size
        lead = self.delta[axis] * (self.pivot[0] if axis == 0 else 1 - self.pivot[1])
        self.offset[axis] = position + lead if axis == 0 else -position - lead


class Canvas:
    def __init__(self, size):
        self.extent = size

    def size(self, axis):
        return self.extent[axis]


class Layout:
    """Lặp lại lượt tính của LayoutRebuilder (UGUI 1.0) cho tới khi kích thước đứng yên."""

    def __init__(self, sprite_size, report):
        self.sprite_size, self.report = sprite_size, report

    def run(self, nodes):
        for _ in range(12):
            before = [(n.rect(), n.driven) for n in nodes]
            for axis in (0, 1):
                for node in reversed(nodes):                # con trước, cha sau
                    self.collect(node, axis)
                for node in nodes:
                    fit = node.parts.get("ContentSizeFitter")
                    mode = fit and int(fit["m_VerticalFit" if axis else "m_HorizontalFit"])
                    if mode:
                        wanted = self.wanted(node, axis)[mode - 1]
                        node.delta[axis] = wanted - node.parent.size(axis) * (node.high[axis] - node.low[axis])
                    self.arrange(node, axis)
            after = [(n.rect(), n.driven) for n in nodes]
            if all(b[1] == a[1] and max(abs(x - y) for x, y in zip(b[0], a[0])) < 1e-6 for b, a in zip(before, after)):
                return
        raise PrefabError("Bố cục không hội tụ, có thể hai layout group kéo qua lại")

    def group(self, node):
        return next(((name, node.parts[name]) for name in GROUPS if name in node.parts), (None, None))

    def wanted(self, node, axis):
        """(nhỏ nhất, mong muốn, co giãn) như LayoutUtility."""
        low, best, flexible = node.sums[axis] if self.group(node)[0] else (0, 0, 0)
        image = node.parts.get("Image")
        if image and image["m_Type"] == "0" and node.parts.get("sprite"):
            best = max(best, self.sprite_size(node.parts["sprite"])[axis])
        if "text" in node.parts:                            # cần số đo font, prefab không có
            self.report(node.path, "kích thước co theo chữ")
            best = max(best, node.size(axis))
        return low, max(low, best), flexible

    def padding(self, group, axis):
        names = ("m_Top", "m_Bottom") if axis else ("m_Left", "m_Right")
        return [int(group["m_Padding"][n]) for n in names]

    def child_sizes(self, group, child, axis):
        name = "Height" if axis else "Width"
        if flag(group["m_ChildControl" + name]):
            low, best, flexible = self.wanted(child, axis)
        else:
            low, best, flexible = child.delta[axis], child.delta[axis], 0
        if flag(group["m_ChildForceExpand" + name]):
            flexible = max(flexible, 1)
        return low, best, flexible

    def collect(self, node, axis):
        name, group = self.group(node)
        if not name:
            return
        inside = [c for c in node.children if c.active]
        padding = sum(self.padding(group, axis))
        if name == "GridLayoutGroup":
            cell, gap = pair(group["m_CellSize"])[axis], pair(group["m_Spacing"])[axis]
            mode, fixed, count = int(group["m_Constraint"]), int(group["m_ConstraintCount"]), len(inside)
            if mode == axis + 1:
                low = best = fixed
            elif mode:
                low = best = math.ceil(count / fixed - 0.001)
            elif axis == 0:
                low, best = 1, math.ceil(math.sqrt(count))
            else:
                low = best = math.ceil(count / self.per_line(node, group, 0))
            total = [padding + (cell + gap) * n - gap for n in (low, best)]
            node.sums[axis] = (*total, 0)
            return
        along = (axis == 1) == (name == "VerticalLayoutGroup")
        low = best = padding
        flexible = 0
        for child in inside:
            sizes = self.child_sizes(group, child, axis)
            if along:
                low, best, flexible = low + sizes[0], best + sizes[1], flexible + sizes[2]
            else:
                low, best = max(low, sizes[0] + padding), max(best, sizes[1] + padding)
                flexible = max(flexible, sizes[2])
        if along and inside:
            low += number(group["m_Spacing"]) * (len(inside) - 1)
            best += number(group["m_Spacing"]) * (len(inside) - 1)
        node.sums[axis] = (low, max(low, best), flexible)

    def per_line(self, node, group, axis):
        """Số ô vừa một hàng (axis 0) hoặc một cột (axis 1) khi lưới không cố định số cột, số hàng."""
        step = pair(group["m_CellSize"])[axis] + pair(group["m_Spacing"])[axis]
        room = node.size(axis) - sum(self.padding(group, axis)) + pair(group["m_Spacing"])[axis] + 0.001
        return max(1, math.floor(room / step)) if step > 0 else 2 ** 31

    def start(self, node, group, axis, required):
        """Điểm bắt đầu theo m_ChildAlignment."""
        first, last = self.padding(group, axis)
        align = int(group["m_ChildAlignment"])
        return first + (node.size(axis) - required - first - last) * (align // 3 if axis else align % 3) / 2

    def arrange(self, node, axis):
        name, group = self.group(node)
        inside = [c for c in node.children if c.active]
        if not name or not inside:
            return
        if name == "GridLayoutGroup":
            self.arrange_grid(node, group, inside, axis)
            return
        align = int(group["m_ChildAlignment"])
        align = (align // 3 if axis else align % 3) / 2
        control = flag(group["m_ChildControl" + ("Height" if axis else "Width")])
        whole = node.size(axis)
        if (axis == 1) != (name == "VerticalLayoutGroup"):
            room = whole - sum(self.padding(group, axis))
            for child in inside:
                low, best, flexible = self.child_sizes(group, child, axis)
                space = min(max(room, low), whole if flexible > 0 else best)
                position = self.start(node, group, axis, space)
                if control:
                    child.place(axis, position, space)
                else:
                    child.place(axis, position + (space - child.delta[axis]) * align)
            return
        low, best, flexible = node.sums[axis]
        position, share = self.padding(group, axis)[0], 0
        if whole > best:
            if flexible == 0:
                position = self.start(node, group, axis, best - sum(self.padding(group, axis)))
            else:
                share = (whole - best) / flexible
        mix = min(max((whole - low) / (best - low), 0), 1) if best != low else 0
        for child in reversed(inside) if flag(group.get("m_ReverseArrangement")) else inside:
            sizes = self.child_sizes(group, child, axis)
            space = sizes[0] + (sizes[1] - sizes[0]) * mix + sizes[2] * share
            if control:
                child.place(axis, position, space)
            else:
                child.place(axis, position + (space - child.delta[axis]) * align)
            position += space + number(group["m_Spacing"])

    def arrange_grid(self, node, group, inside, axis):
        cell, gap = pair(group["m_CellSize"]), pair(group["m_Spacing"])
        if axis == 0:
            for child in inside:
                for side in (0, 1):
                    child.place(side, 0, cell[side])
            return
        count = len(inside)
        mode, fixed = int(group["m_Constraint"]), int(group["m_ConstraintCount"])
        columns = fixed if mode == 1 else math.ceil(count / fixed) if mode == 2 else self.per_line(node, group, 0)
        rows = fixed if mode == 2 else math.ceil(count / fixed) if mode == 1 else self.per_line(node, group, 1)
        across = int(group["m_StartAxis"]) == 0
        line = columns if across else rows
        lines = math.ceil(count / line)
        used = (min(columns, count), min(rows, lines)) if across else (min(columns, lines), min(rows, count))
        corner = int(group["m_StartCorner"])
        origin = [self.start(node, group, i, used[i] * cell[i] + (used[i] - 1) * gap[i]) for i in (0, 1)]
        for index, child in enumerate(inside):
            at = [index % line, index // line] if across else [index // line, index % line]
            for side, flipped in ((0, corner % 2), (1, corner // 2)):
                slot = used[side] - 1 - at[side] if flipped else at[side]
                child.place(side, origin[side] + (cell[side] + gap[side]) * slot, cell[side])


def layout(prefab, canvas, sprite_size, logic=()):
    """Dựng cây kết quả. `logic` là tên các script chỉ điều khiển dữ liệu, không vẽ gì."""
    objects = prefab.objects
    attached, below = {}, {}
    for key, item in objects.items():
        owner = prefab.get(item["data"].get("m_GameObject"))
        if owner:
            attached.setdefault(owner, []).append(key)
        if item["kind"] in ("RectTransform", "Transform"):
            below.setdefault(prefab.get(item["data"]["m_Father"]), []).append(key)
    if len(below.get(None, [])) != 1:
        raise PrefabError(f"{prefab.path}: cần đúng một node gốc, có {len(below.get(None, []))}")
    nodes, by_object, by_part = [], {}, {}

    def grow(key, parent, path):
        if objects[key]["kind"] != "RectTransform":
            prefab.report(path, "Transform thường, không phải UI")
            return None
        node = Node(prefab, key, parent, path)
        nodes.append(node)
        by_object[node.object] = node
        order = [prefab.get(row["component"]) for row in objects[node.object]["data"]["m_Component"]]
        for part in [p for p in order if p] + [p for p in attached[node.object] if p not in order]:
            by_part[part] = node
            name = prefab.script(objects[part])
            if name in INERT or name in logic or not flag(objects[part]["data"].get("m_Enabled", "1")):
                continue
            if name not in SUPPORTED:
                prefab.report(path, name)
            elif name in node.parts:
                prefab.report(path, f"hai {name} trên cùng node")
            else:
                node.parts[name] = objects[part]["data"]
        describe(prefab, node)
        known = [prefab.get(c) for c in objects[key]["data"]["m_Children"]]
        used = set()
        for child in [k for k in known if k] + [k for k in below.get(key, []) if k not in known]:
            info = objects[prefab.get(objects[child]["data"]["m_GameObject"])]["data"]
            label = base = info["m_Name"].replace("/", "_") or "_"
            count = 1
            while label in used:
                count += 1
                label = f"{base}#{count}"
            used.add(label)
            made = grow(child, node, f"{path}/{label}" if path else label)
            if made:
                node.children.append(made)
        return node

    root = grow(below[None][0], Canvas(canvas), "")
    if root is None:
        raise PrefabError(f"{prefab.path}: node gốc không phải RectTransform")
    Layout(sprite_size, prefab.report).run(nodes)

    def path_of(value):
        key = prefab.get(value)
        found = by_object.get(key) or by_part.get(key)
        return None if found is None else found.path

    tree = export(prefab, root, path_of)
    found = dict(walk(tree))
    for path, node in found.items():
        # prefab_view.gd mới dựng được danh sách cuộn dọc, xếp thành cột, không lề. ScrollRect bật cả hai chiều mà phần
        # cuộn không rộng hơn khung nhìn thì chiều ngang không có gì để cuộn.
        if "scroll" in node:
            content = found.get(node["scroll"]["content"], {})
            flow = content.get("flow", {})
            view = found.get(node["scroll"]["viewport"], {})
            wide = "rect" in content and "rect" in view and content["rect"][2] > view["rect"][2] + 1
            if (not node["scroll"]["axes"][1] or (node["scroll"]["axes"][0] and wide) or not view
                    or flow.get("kind") != "column" or any(flow["padding"])):
                prefab.report(path, "ScrollRect không phải danh sách cuộn dọc xếp thành cột, không lề")
    return tree


def describe(prefab, node):
    """Đọc phần hình và chữ trước khi tính bố cục, vì kích thước mong muốn cần tới chúng."""
    parts, report = node.parts, lambda what: prefab.report(node.path, what)
    bundle = parts.get("SpriteFromAssetBundle")
    image = parts.get("Image")
    if bundle and all(bundle[k] for k in ("_BundleDir", "_AtlasName", "_SpriteName")):
        parts["sprite"] = sprite_key(bundle["_BundleDir"], bundle["_SpriteName"])
        if flag(bundle.get("_PixelPerfectOnPlay")):
            report("SpriteFromAssetBundle tự đổi kích thước theo sprite")
    if image:
        if image["m_Sprite"].get("fileID", "0") != "0" and "sprite" not in parts:
            report("Image dùng sprite nằm ngoài bundle")
        if image["m_Type"] not in ("0", "1"):
            report(f"Image kiểu {({'2': 'Tiled', '3': 'Filled'}).get(image['m_Type'], image['m_Type'])}")
        for name, normal in (("m_PreserveAspect", "0"), ("m_FillCenter", "1"), ("m_PixelsPerUnitMultiplier", "1")):
            if image.get(name, normal) != normal:
                report(f"Image {name}={image[name]}")
    text = parts.get("TextMeshProUGUI")
    if text:
        style = int(text["m_fontStyle"])
        value = text["m_text"]
        if flag(text.get("m_parseCtrlCharacters", "1")):
            value = control_characters(value)
        names = [name for bit, name in STYLES.items() if style & bit]
        if style & ~sum(STYLES):
            report(f"kiểu chữ {style}")
        if "upper" in names:
            value = re.sub(r"(<[^<>]*>)|([^<]+)", lambda m: m[1] or m[2].upper(), value)
        tint = color(text["m_fontColor"])
        runs, unknown = rich_text(value, tint) if flag(text["m_isRichText"]) else ([[value, tint]], [])
        for tag in unknown:
            report(f"thẻ chữ {tag}")
        for name in ("m_enableAutoSizing", "m_enableVertexGradient", "m_isRightToLeft"):
            if flag(text.get(name)):
                report(f"TextMeshProUGUI {name}")
        for name in ("m_characterSpacing", "m_wordSpacing", "m_lineSpacing", "m_paragraphSpacing"):
            if number(text.get(name, "0")):
                report(f"TextMeshProUGUI {name}={text[name]}")
        if any(number(v) for v in text.get("m_margin", {}).values()):
            report("TextMeshProUGUI m_margin")
        across = {"1": "left", "2": "center", "4": "right", "8": "fill"}.get(text["m_HorizontalAlignment"])
        down = {"256": "top", "512": "middle", "1024": "bottom"}.get(text["m_VerticalAlignment"])
        if not across or not down:
            report(f"căn lề {text['m_HorizontalAlignment']}/{text['m_VerticalAlignment']}")
        over = {"0": "show", "1": "ellipsis", "2": "clip", "3": "clip", "4": "clip"}.get(text["m_overflowMode"])
        if not over:
            report(f"TextMeshProUGUI m_overflowMode={text['m_overflowMode']}")
        parts["text"] = {"value": "".join(r[0] for r in runs), "size": number(text["m_fontSize"]), "color": tint,
                         "align": [across or "left", down or "middle"], "wrap": flag(text["m_enableWordWrapping"]),
                         "overflow": over or "show"}
        if names:
            parts["text"]["style"] = names
        if len(runs) > 1 or runs and runs[0][1] != tint:
            parts["text"]["runs"] = runs


def export(prefab, node, path_of):
    parts, out = node.parts, {"name": node.path.rsplit("/", 1)[-1] or node.name}
    out["rect"] = [round(v, 3) + 0.0 for v in node.rect()]
    anchor = [node.low[0], 1 - node.high[1], node.high[0], 1 - node.low[1]]
    if any(anchor):
        out["anchor"] = [round(v, 4) + 0.0 for v in anchor]
    if not node.active:
        out["hidden"] = True
    if "Image" in parts:
        image = parts["Image"]
        out["image"] = {"color": color(image["m_Color"])}
        if "sprite" in parts:
            out["image"]["sprite"] = parts["sprite"]
        if image["m_Type"] == "1":
            out["image"]["sliced"] = True
    if "RawImage" in parts:
        out["raw"] = {"color": color(parts["RawImage"]["m_Color"])}
    if not all(flag(parts[name].get("m_RaycastTarget", "1")) for name in ("Image", "RawImage") if name in parts):
        out["through"] = True
    if "text" in parts:
        out["text"] = parts["text"]
    for name in ("Button", "Toggle", "Slider"):
        if name not in parts:
            continue
        data = parts[name]
        entry = out[name.lower()] = {}
        if not flag(data["m_Interactable"]):
            entry["disabled"] = True
        target = path_of(data["m_TargetGraphic"])
        if target is not None and data["m_Transition"] == "1":
            scale = number(data["m_Colors"]["m_ColorMultiplier"])
            entry["tint"] = {"target": target, **{state: [round(v * scale, 4) for v in color(data["m_Colors"][key])]
                             for state, key in (("normal", "m_NormalColor"), ("pressed", "m_PressedColor"),
                                                ("disabled", "m_DisabledColor"))}}
        elif data["m_Transition"] not in ("0", "1"):
            prefab.report(node.path, f"{name} m_Transition={data['m_Transition']}")
        if name == "Toggle":
            entry["on"] = flag(data["m_IsOn"])
            if path_of(data["graphic"]) is not None:
                entry["mark"] = path_of(data["graphic"])
            if path_of(data["m_Group"]) is not None:
                entry["group"] = path_of(data["m_Group"])
            swap = parts.get("UIToggleSprite")
            if swap:
                entry["swap"] = {"target": path_of(swap["UIImage_Background"]),
                                 "off": sprite_key(swap["_BundleDir"], swap["_NormalSprite"]),
                                 "on": sprite_key(swap["_BundleDir"], swap["_ActiveSprite"])}
        if name == "Button" and "UIButtonSprite" in parts:
            swap = parts["UIButtonSprite"]
            if path_of(swap["UISprite"]) is not None and swap["_BundleDir"]:
                entry["swap"] = {"target": path_of(swap["UISprite"]),
                                 "normal": sprite_key(swap["_BundleDir"], swap["_NormalSpriteName"]),
                                 "disabled": sprite_key(swap["_BundleDir"], swap["_DisabledSpriteName"])}
            if path_of(swap["UIText"]) is not None and not flag(swap["UseOriginColor"]):
                prefab.report(node.path, "UIButtonSprite đổi màu chữ")
        if name == "Slider":
            if data["m_Direction"] != "0":
                prefab.report(node.path, f"Slider m_Direction={data['m_Direction']}")
            low, high = number(data["m_MinValue"]), number(data["m_MaxValue"])
            entry["fill"] = path_of(data["m_FillRect"])
            entry["value"] = (number(data["m_Value"]) - low) / (high - low) if high > low else 0.0
    if "ScrollRect" in parts:
        data = parts["ScrollRect"]
        out["scroll"] = {"content": path_of(data["m_Content"]), "viewport": path_of(data["m_Viewport"]),
                         "axes": [flag(data["m_Horizontal"]), flag(data["m_Vertical"])]}
    if "RectMask2D" in parts:
        out["clip"] = True
    if "UITabPanel" in parts:
        out["tabs"] = [{"header": path_of(tab["TabHeader"]), "content": path_of(tab["Content"]),
                        "off": sprite_key(tab["BundleDir"], tab["TabHeaderNormalSprite"]),
                        "on": sprite_key(tab["BundleDir"], tab["TabHeaderActiveSprite"])}
                       for tab in parts["UITabPanel"]["UITabHeaders"]]
    for name in GROUPS:
        if name in parts:
            data = parts[name]
            pad = data["m_Padding"]
            entry = out["flow"] = {"kind": {"H": "row", "V": "column", "G": "grid"}[name[0]],
                                   "padding": [int(pad["m_" + side]) for side in ("Left", "Top", "Right", "Bottom")]}
            entry["gap"] = pair(data["m_Spacing"]) if name[0] == "G" else number(data["m_Spacing"])
    if node.children:
        out["children"] = [export(prefab, child, path_of) for child in node.children]
    return out


def prune(tree, hold=(), drop=(), places=()):
    """Bỏ các nhánh `drop`, đánh dấu các nhánh `hold` để client giữ số đo mà không dựng node. `places` như `hold`
    nhưng bỏ cả hình, chỉ còn chỗ đặt, cách xếp và kiểu chữ."""
    found = dict(walk(tree))
    for path in (*hold, *drop, *places):
        if path not in found:
            raise PrefabError(f"Prefab không có node {path}")
    for path in (*hold, *places):
        found[path]["hold"] = True
    for path in places:
        for _, node in walk(found[path]):
            for key in node.keys() - {"name", "rect", "anchor", "children", "text", "flow", "hold"}:
                del node[key]
    for path in drop:
        parent = found[path.rpartition("/")[0]]
        parent["children"] = [child for child in parent["children"] if child is not found[path]]


def sprites_of(tree):
    """Khóa của mọi hình mà cây dùng, kể cả hình của trạng thái bật, tắt và khóa."""
    found = set()
    for _, node in walk(tree):
        found.add(node.get("image", {}).get("sprite"))
        for states in [node.get("toggle", {}).get("swap", {}), *node.get("tabs", [])]:
            found.update((states.get("off"), states.get("on")))
        swap = node.get("button", {}).get("swap", {})
        found.update((swap.get("normal"), swap.get("disabled")))
    return found - {None, ""}


def walk(tree, path=""):
    """(đường dẫn, node) theo thứ tự vẽ. Đường dẫn của node gốc là chuỗi rỗng."""
    yield path, tree
    for child in tree.get("children", []):
        yield from walk(child, f"{path}/{child['name']}" if path else child["name"])
