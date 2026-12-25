#!/usr/bin/env python3
"""Cổng CI kiến trúc (docs/architecture.md §2.1), thay scripts/boundaries.py.

Mỗi dòng vi phạm có dạng "<luật> | <file hoặc folder>: <nội dung>", không chứa số dòng code:
  0-bo-cuc      file nằm ngoài bố cục app/, src/, libs/<tên>/src/, tests/ (§1)
  1-tham-chieu  tham chiếu vượt ranh giới module (quy tắc 1, 2, 9), hoặc đường dẫn không kiểm được
  1-tuong-doi   tham chiếu file trong repo không viết bằng đường tương đối (quy tắc 2); .tscn và .tres được dùng res://
  2-cau-truc    folder có code thiếu AGENTS.md, module.gd, contract/ hoặc tests/
  3-contract    contract/ có logic
  3-cua         module.gd có thứ khác ngoài hàm tạo và const trỏ vào contract/
  4-toan-cuc    class_name, Autoload, tra cứu node lên cha, gọi ngược bằng Callable hay signal
  5-io          game/, ui/, flow/ tự làm IO
  6-export      bộ lọc export còn để lọt tests/ hoặc check.gd

Code chưa dời (client/game, client/ui, client/infra, client/app/flow.gd...) được coi là module theo folder
hiện có, nên vi phạm bên trong nó cũng được liệt kê. Cổng chỉ đọc tĩnh: truy cập động vẫn phải soát bằng mắt.

Vi phạm có sẵn ghi trong scripts/architecture_baseline.txt. Cổng hỏng khi có vi phạm ngoài danh sách và khi
danh sách còn dòng đã hết vi phạm. Cổng không bao giờ tự ghi danh sách.

Khi dời file, dòng cũ được đổi đường dẫn theo. So với REF, mỗi dòng mới phải khớp một-một với một dòng đã bỏ, cùng
luật và cùng nội dung sau khi thay đường dẫn theo các file git nhận là đổi tên. Chỉ lý do trong ngoặc của
1-tham-chieu được khác, vì cặp file vẫn là cặp cũ. Tổng số dòng không được tăng.

Cách dùng:
  architecture_gate.py [repo]                  kiểm, so với danh sách
  architecture_gate.py [repo] --against REF    như trên; hỏng nếu danh sách có vi phạm mới so với REF,
                                               cảnh báo khi vừa sửa contract/ vừa sửa phần cài đặt
  architecture_gate.py [repo] --require-empty  như trên và hỏng nếu danh sách chưa rỗng
  architecture_gate.py [repo] --print          in mọi vi phạm hiện có
  architecture_gate.py [repo] --summary        đếm vi phạm theo luật và folder
  architecture_gate.py [repo] --review         in các dòng nối signal cần soát bằng mắt
"""
import argparse
import os
import re
import subprocess
import sys
from collections import Counter
from pathlib import Path
from posixpath import basename, dirname, join, normpath

ROOT = "client"
SRC = "client/src"
APP = "client/app"
TESTS = "client/tests"
BASELINE = "scripts/architecture_baseline.txt"
CODE = (".gd", ".tscn", ".tres", ".gdshader")
# Folder có một trong các loại này là module, kể cả loại cổng không đọc được bên trong.
LOGIC = CODE + (".gdshaderinc", ".scn", ".res", ".cs")
ENTRY = ("main.tscn", "main.gd", "check.gd")
CHECKS = ("client/check.gd", "client/app/check.gd")
SPECIAL = ("contract", "tests")

LEX = re.compile(r'''(?P<comment>\#[^\n]*)|r?(?:"""(?P<a>(?:\\.|[^\\])*?)"""|\'\'\'(?P<b>(?:\\.|[^\\])*?)\'\'\''''
                 r'''|"(?P<c>(?:\\.|[^"\\])*)"|'(?P<d>(?:\\.|[^'\\])*)')''', re.S)
LITERAL = r'"\x00(\d+)"'
LOAD = re.compile(r'(?<![\w.])(?:ResourceLoader\s*\.\s*)?(preload|load|load_threaded_request|load_threaded_get)\s*\(\s*')
FORBIDDEN = re.compile(
    r'\b(?:get_parent|get_owner|find_parent|find_child|get_node|get_node_or_null|Callable|call_deferred|emit_signal'
    r'|class_name)\b|/root/|\$"?(?:\.\.|/)'
    r'|get_tree\(\)\.(?:root|get_root|current_scene|call_group|get_nodes_in_group|get_first_node_in_group)\b')
IO = re.compile(
    r'HTTPRequest|HTTPClient|FileAccess|DirAccess|ConfigFile|ResourceSaver|ZIPReader|ZIPPacker|StreamPeer|PacketPeer'
    r'|TCPServer|UDPServer|WebSocket|KtmTransport|user://')
CALL = re.compile(r'\b([a-z_]\w*)\s*\(')


class Source:
    """Một file .gd: bỏ chú thích, tách chuỗi ra khỏi code."""

    def __init__(self, text):
        self.strings = []
        clean = []
        last = 0
        code = []
        for m in LEX.finditer(text):
            code.append(text[last:m.start()])
            clean.append(text[last:m.start()])
            last = m.end()
            if m.group("comment") is None:
                code.append('"\x00%d"' % len(self.strings))
                clean.append(m.group())
                self.strings.append(next(g for g in m.group("a", "b", "c", "d") if g is not None))
        code.append(text[last:])
        clean.append(text[last:])
        self.code = "".join(code)
        self.clean = "".join(clean)

    def statements(self):
        """Các câu lệnh logic (thụt lề, nội dung): nối dòng trong ngoặc và dòng kết thúc bằng gạch chéo ngược."""
        out, depth, parts, indent = [], 0, [], 0
        for line in self.code.split("\n"):
            if not parts:
                if not line.strip():
                    continue
                indent = len(line) - len(line.lstrip())
            more = line.rstrip().endswith("\\")
            parts.append(line.strip().rstrip("\\").strip())
            depth += sum(line.count(c) for c in "([{") - sum(line.count(c) for c in ")]}")
            if depth <= 0 and not more:
                out += [(indent, s.strip()) for s in " ".join(parts).split(";") if s.strip()]
                parts, depth = [], 0
        if parts:
            out.append((indent, " ".join(parts)))
        return out


class Repo:
    def __init__(self, root):
        self.root = Path(root).resolve()
        self.files = [f for f in self.list_files() if not any(p.startswith(".") for p in f.split("/")[:-1])]
        self.known = set(self.files)
        self.code = [f for f in self.files if f.endswith(CODE)]
        self.sources = {f: Source(self.read(f)) for f in self.code if f.endswith(".gd")}
        self.libs = sorted({"/".join(f.split("/")[:3]) for f in self.files
                            if f.startswith("client/libs/") and f.count("/") > 2})

    def list_files(self):
        """File git đang quản lý hoặc sắp thêm; ngoài git thì mọi file. Bỏ file sinh ra (.godot, thư viện đã build)."""
        if (self.root / ".git").exists():
            out = subprocess.run(["git", "-C", str(self.root), "ls-files", "-z", "--cached", "--others",
                                  "--exclude-standard", "--", ROOT], check=True, capture_output=True).stdout.decode()
            names = set(filter(None, out.split("\0")))
        else:
            names = {p.relative_to(self.root).as_posix() for p in (self.root / ROOT).rglob("*")}
        return sorted(n for n in names if (self.root / n).is_file())

    def read(self, rel):
        return (self.root / rel).read_text(encoding="utf-8", errors="replace")

    def zone(self, f):
        """Cây chứa file: src, thư viện, app, tests, hoặc cũ (chưa dời)."""
        parts = f.split("/")
        if f.startswith(SRC + "/"):
            return SRC
        if parts[1] == "libs" and len(parts) > 4 and parts[3] == "src":
            return "/".join(parts[:4])
        if f.startswith(APP + "/"):
            return APP
        if f.startswith(TESTS + "/"):
            return TESTS
        return ROOT

    def owner(self, f):
        """Module chứa file: folder gần nhất, không tính contract/ và tests/."""
        base = self.zone(f)
        if base == TESTS:
            return TESTS
        inner = f[len(base) + 1:].split("/")[:-1]
        for i, part in enumerate(inner):
            if part in SPECIAL:
                inner = inner[:i]
                break
        return "/".join([base] + inner)

    def part(self, f):
        """contract, tests hoặc None: phần đặc biệt của module chứa file."""
        if self.zone(f) == TESTS:
            return "tests"
        rest = f[len(self.owner(f)) + 1:].split("/")
        return rest[0] if len(rest) > 1 and rest[0] in SPECIAL else None


def is_lib(zone):
    return zone.startswith("client/libs/")


def entry(f):
    """File điểm vào của game, ở chỗ mới (app/) hoặc chỗ cũ (gốc client/)."""
    return basename(f) in ENTRY and dirname(f) in (ROOT, APP)


def forbidden_edge(repo, src, dst):
    """None nếu src được tham chiếu dst, ngược lại là lý do."""
    zs, zd, ms, md = repo.zone(src), repo.zone(dst), repo.owner(src), repo.owner(dst)
    door = dst == md + "/module.gd"
    lib_door = is_lib(zd) and dst == zd + "/module.gd"
    if repo.part(dst) == "tests" and not (repo.part(src) == "tests" and ms == md):
        return None if src in CHECKS and zd == TESTS else "file test"
    if dst in CHECKS:
        return "check.gd chỉ để chạy test"
    if repo.part(src) == "contract":
        if ms == md and repo.part(dst) == "contract" or lib_door and not is_lib(zs):
            return None
        return "contract chỉ dùng contract cùng module hoặc module.gd của thư viện"
    if ms == md:
        return None
    if zs == APP and ms == APP and zd in (SRC, ROOT) or zs == TESTS:
        if dst == SRC + "/module.gd" or zs == TESTS and lib_door:
            return None
        return "app/ chỉ gọi src/module.gd" if zs == APP else "client/tests chỉ gọi src/module.gd hoặc module.gd của thư viện"
    if is_lib(zs) and zd != zs:
        return "thư viện phải độc lập hoàn toàn"
    if is_lib(zd) and zd != zs:
        if lib_door and zs != APP:
            return None
        return "app/ chỉ gọi src/module.gd" if zs == APP else "không phải src/module.gd của thư viện"
    if (ms + "/").startswith(md + "/"):
        return "module con gọi tổ tiên"
    if dirname(md) == ms:
        return None if door else "phần bên trong của module con"
    if md.startswith(ms + "/"):
        return "module cháu"
    return "module khác nhánh"


def references(repo, f):
    """(đường dẫn viết trong file, có phải lệnh nạp) của mọi tham chiếu; None là lệnh nạp không đọc tĩnh được."""
    if not f.endswith(".gd"):
        text = repo.read(f)
        if f.endswith(".gdshader"):
            return [(p, True) for p in re.findall(r'^\s*#include\s+"([^"]*)"', text, re.M)]
        found = []
        for tag in re.findall(r'^\[ext_resource\b.*$', text, re.M):
            path = re.search(r'\bpath="([^"]*)"', tag)
            found.append((path.group(1) if path else None, True))
        if re.search(r'^\[sub_resource\b[^\n]*type="GDScript"', text, re.M):
            found.append((None, True))
        return found + [(p, False) for p in re.findall(r'"(res://[^"]*)"', text)]
    source = repo.sources[f]
    found, used = [], set()
    own_load = re.search(r'\bfunc\s+load\s*\(', source.code)
    for m in LOAD.finditer(source.code):
        if re.search(r'\bfunc\s+$', source.code[:m.start()][-20:]) or m.group().startswith("load") and own_load:
            continue
        literal = re.compile(LITERAL + r'\s*[,)]').match(source.code, m.end())
        if literal:
            used.add(int(literal.group(1)))
        found.append((source.strings[int(literal.group(1))] if literal else None, True))
    for m in re.finditer(r'\bextends\s+' + LITERAL, source.code):
        used.add(int(m.group(1)))
        found.append((source.strings[int(m.group(1))], True))
    return found + [(s, False) for i, s in enumerate(source.strings)
                    if i not in used and s.startswith(("res://", "uid://"))]


def check_references(repo):
    out = []
    for f in repo.code:
        for path, loads in references(repo, f):
            if path is None:
                out.append(f"1-tham-chieu | {f}: lệnh nạp hoặc script nhúng không đọc tĩnh được")
                continue
            if path.startswith("uid://"):
                out.append(f"1-tham-chieu | {f}: {path} không kiểm được, dùng đường tương đối")
                continue
            absolute = path.startswith("res://")
            if not absolute and "://" in path:
                continue                                   # user:// thuộc luật IO
            dst = normpath(join(ROOT, path[6:]) if absolute else join(dirname(f), path))
            if dst not in repo.known:
                if loads or dst.endswith(CODE):
                    out.append(f"1-tham-chieu | {f}: {path} không có trong client/")
                continue
            if absolute and not f.endswith((".tscn", ".tres")):
                out.append(f"1-tuong-doi | {f}: {path}")
            why = forbidden_edge(repo, f, dst)
            if why:
                out.append(f"1-tham-chieu | {f}: {dst} ({why})")
    return out


def check_layout(repo):
    out = []
    for f in repo.files:
        parts = f.split("/")
        if len(parts) > 2 and parts[1] not in ("app", "src", "libs", "tests"):
            out.append(f"0-bo-cuc | client/{parts[1]}: folder ngoài app/, src/, libs/, tests/")
        if not f.endswith(CODE):
            continue
        zone = repo.zone(f)
        if zone == ROOT or zone == APP and not (entry(f) and dirname(f) == APP):
            out.append(f"0-bo-cuc | {f}: chưa nằm đúng chỗ trong bố cục")
    return out


def modules(repo):
    found = {SRC} | {lib + "/src" for lib in repo.libs}
    for f in repo.files:
        if repo.zone(f) == TESTS or not f.endswith(LOGIC):
            continue
        module, zone = repo.owner(f), repo.zone(f)
        while module != zone:
            found.add(module)
            module = dirname(module)
    return sorted(m for m in found if m != "client/libs" and m not in repo.libs)


def check_structure(repo):
    out = []
    for m in modules(repo):
        for need in ("AGENTS.md", "module.gd"):
            if f"{m}/{need}" not in repo.known:
                out.append(f"2-cau-truc | {m}: thiếu {need}")
        for need in SPECIAL:
            if not any(f.startswith(f"{m}/{need}/") for f in repo.files):
                out.append(f"2-cau-truc | {m}: thiếu {need}/")
    return out


def name_of(statement):
    m = re.match(r'(?:static\s+)?(?:func|var|class|signal|const|enum)\s+(\w+)', statement)
    return m.group() if m else re.sub(LITERAL, '"..."', statement)[:60]


def contract_logic(source):
    """Tên các khai báo có logic. Hợp lệ: hàm @abstract, biến dữ liệu, enum, const, class."""
    out, skip, pending = [], None, False
    classes = [(-1, False)]                                # (thụt lề, @abstract) của các class đang mở
    todo = source.statements()[::-1]
    while todo:
        indent, text = todo.pop()
        if skip is not None and indent > skip:
            continue
        skip = None
        notes = re.match(r'(?:@\w+(?:\([^)]*\))?\s*)*', text).group()
        text = text[len(notes):]
        abstract, pending = pending or "@abstract" in notes, False
        if not text:
            pending = abstract
            continue
        while indent <= classes[-1][0]:
            classes.pop()
        initial = text.split("(", 1)[-1] if re.match(r'(?:static\s+)?func\b', text) else text
        calls = [c for c in CALL.findall(initial) if c not in ("preload", "new")]
        if re.match(r'extends\b', text):
            if indent == 0 and abstract:
                classes[0] = (-1, True)
            ok = True
        elif re.match(r'class\s', text):
            classes.append((indent, abstract))
            body = text.split(":", 1)[-1].strip()
            if body:
                todo.append((indent + 1, body))
            ok = True
        elif re.match(r'func\s', text):
            ok = abstract and not calls
        elif re.match(r'var\s', text):
            accessor = re.search(r':\s*$|\b[sg]et\s*[=(:]', text)
            ok = not (classes[-1][1] or accessor or calls)
        else:
            ok = re.match(r'(?:const|enum)\b', text) and not calls or re.fullmatch(r'pass|' + LITERAL, text)
        if not ok:
            out.append(name_of(text))
            skip = indent
    return out


def closing(text, start):
    """Vị trí ngay sau ngoặc đóng của ngoặc mở tại start."""
    depth = 0
    for i in range(start, len(text)):
        depth += {"(": 1, ")": -1}.get(text[i], 0)
        if depth == 0:
            return i + 1
    return len(text)


def constructs(body):
    """Thân hàm tạo: đúng một câu return <kiểu>.new(...) hoặc .instantiate(...), không truyền lambda."""
    if len(body) != 1:
        return False
    m = re.match(r'return\s+(?:preload\s*\(\s*' + LITERAL + r'\s*\)|\w+(?:\.\w+)*?)\s*\.\s*(?:new|instantiate)\s*\(', body[0])
    return bool(m) and closing(body[0], m.end() - 1) == len(body[0]) and not re.search(r'\bfunc\b', body[0])


def door_logic(source):
    out = []
    lines = source.statements()
    i = 0
    while i < len(lines):
        indent, text = lines[i]
        i += 1
        body = []
        while i < len(lines) and lines[i][0] > indent:
            body.append(lines[i][1])
            i += 1
        ok = bool(re.match(r'extends\b', text)) and not body
        const = re.fullmatch(r'const\s+\w+\s*(?::=|=)\s*preload\s*\(\s*' + LITERAL + r'\s*\)', text)
        if const:
            ok = normpath(source.strings[int(const.group(1))]).startswith("contract/")
        elif re.match(r'static\s+func\s+\w+\s*\(', text):
            tail = text[closing(text, text.index("(")):]
            inline = tail.split(":", 1)[-1].strip()
            ok = constructs(([inline] if inline else []) + body)
        if not ok:
            out.append(name_of(text))
    return out


def check_contract(repo):
    out = []
    for f in repo.code:
        if repo.part(f) == "contract":
            if not f.endswith(".gd"):
                out.append(f"3-contract | {f}: contract/ chỉ chứa file .gd")
                continue
            out += [f"3-contract | {f}: {name}" for name in contract_logic(repo.sources[f])]
    return out


def check_door(repo):
    return [f"3-cua | {f}: {name}" for f in repo.sources
            if basename(f) == "module.gd" and dirname(f) == repo.owner(f) for name in door_logic(repo.sources[f])]


def check_globals(repo):
    out = [f"4-toan-cuc | {f}: {token}" for f, s in repo.sources.items() for token in FORBIDDEN.findall(s.clean)]
    if "client/project.godot" in repo.known:
        section = re.search(r'^\[autoload\]\s*$(.*?)(?=^\[|\Z)', repo.read("client/project.godot"), re.S | re.M | re.I)
        if section:
            names = re.findall(r'^\s*([\w/]+)\s*=', section.group(1), re.M) or ["mục [autoload]"]
            out += [f"4-toan-cuc | client/project.godot: Autoload {name}" for name in names]
    return out


def check_io(repo):
    out = []
    for f, source in repo.sources.items():
        parts = f.split("/")
        if parts[1] == "src":
            parts = parts[1:]
        area = parts[1] if len(parts) > 2 else ""
        if area not in ("game", "ui", "flow", "app") or repo.part(f) == "tests" or entry(f):
            continue
        out += [f"5-io | {f}: {token}" for token in IO.findall(source.clean)]
        if area in ("game", "ui"):
            out += [f"5-io | {f}: {token}" for token in re.findall(r'https?://', source.clean)]
    return out


def excluded(path, filters):
    """Khớp như EditorExportPlatform: * nuốt cả dấu /, không phân biệt hoa thường, thử có và không có res://."""
    for item in filter(None, (p.strip() for p in filters.split(","))):
        pattern = "".join(".*" if c == "*" else "." if c == "?" else re.escape(c) for c in item)
        if re.fullmatch(pattern, path, re.I | re.S) or re.fullmatch(pattern, "res://" + path, re.I | re.S):
            return True
    return False


def check_export(repo):
    presets = []
    if "client/export_presets.cfg" in repo.known:
        text = repo.read("client/export_presets.cfg")
        for part in re.split(r'^\[preset\.\d+\]\s*$', text, flags=re.M)[1:]:
            name = re.search(r'^name="([^"]*)"', part, re.M)
            rule = re.search(r'^exclude_filter="([^"]*)"', part, re.M)
            presets.append((f"client/export_presets.cfg [{name.group(1) if name else '?'}]", rule.group(1) if rule else ""))
    for script in sorted((repo.root / "scripts").glob("export_*.py")):
        text = script.read_text(encoding="utf-8")
        if "exclude_filter" in text:
            rules = re.findall(r'"([^"\n]*(?:check\.gd|tests/\*)[^"\n]*)"', text) or [""]
            presets += [(f"scripts/{script.name}", rule) for rule in rules]
    # Đường mẫu bắt bộ lọc thiếu ngay cả khi folder đó chưa có file nào.
    probes = {"app/check.gd": "app/check.gd", "tests/x.gd": "client/tests/",
              "src/tests/x.gd": "tests/ của module", "src/a/b/tests/c/x.gd": "tests/ của module",
              "libs/a/src/tests/x.gd": "tests/ của thư viện"}
    for f in repo.files:
        if repo.part(f) == "tests" or f in CHECKS:
            probes.setdefault(f[len(ROOT) + 1:], "check.gd" if f in CHECKS else dirname(f) + "/")
    return [f"6-export | {name}: bản export còn chứa {label}"
            for name, rule in presets for path, label in probes.items() if not excluded(path, rule)]


RULES = [check_layout, check_references, check_structure, check_contract, check_door, check_globals, check_io, check_export]


def violations(root):
    repo = Repo(root)
    return sorted({line for rule in RULES for line in rule(repo)})


def baseline_lines(text):
    return [line.rstrip() for line in text.splitlines() if line.strip() and not line.startswith("#")]


def read_baseline(root):
    path = Path(root) / BASELINE
    return baseline_lines(path.read_text(encoding="utf-8")) if path.is_file() else []


def compare(root):
    """(vi phạm ngoài danh sách, dòng đã hết vi phạm, dòng trùng, tổng vi phạm)."""
    now, listed = set(violations(root)), read_baseline(root)
    repeated = sorted(line for line, n in Counter(listed).items() if n > 1)
    return sorted(now - set(listed)), sorted(set(listed) - now), repeated, len(now)


def git(root, *args):
    return subprocess.run(["git", "-C", str(root), *args], capture_output=True, text=True, encoding="utf-8")


def renames(root, ref):
    """{đường dẫn cũ: đường dẫn mới} của các file git nhận là đổi tên từ ref tới cây làm việc."""
    diff = git(root, "diff", "--name-status", "-z", "-M", "-l0", "--diff-filter=R", ref, "--", ROOT)
    if diff.returncode:
        raise SystemExit(f"Không so được với {ref}: {diff.stderr.strip()}")
    parts = diff.stdout.split("\0")
    return {parts[i + 1]: parts[i + 2] for i in range(0, len(parts) - 2, 3)}


def moved_folders(moved):
    """{folder cũ: folder mới}. Folder tách làm nhiều nơi chỉ tính nơi nhận nhiều file nhất."""
    votes = {}
    for old, new in moved.items():
        while basename(old) == basename(new) and "/" in old and "/" in new:
            old, new = dirname(old), dirname(new)
            if old != new:
                votes.setdefault(old, Counter())[new] += 1
    return {old: count.most_common(1)[0][0] for old, count in votes.items()}


def identity(line, moved, folders):
    """Vi phạm sau khi thay đường dẫn theo file đã dời. Bỏ lý do của 1-tham-chieu, giữ nguyên mọi phần khác."""
    def place(path):
        return moved.get(path) or folders.get(path) or path

    rule, rest = line.split(" | ", 1)
    subject, detail = rest.split(": ", 1)
    if rule == "1-tham-chieu":
        target = re.fullmatch(r"(client/\S+) \(.*\)", detail)
        detail = place(target.group(1)) if target else detail
    elif rule == "1-tuong-doi" and detail.startswith("res://"):
        detail = "res://" + place(join(ROOT, detail[6:]))[len(ROOT) + 1:]
    return rule, place(subject), detail


def added_lines(root, ref):
    """Dòng danh sách là vi phạm mới so với ref. Lần đầu (ref chưa có file danh sách) thì được phép.

    Dòng của file đã dời hợp lệ khi khớp với một dòng đã bỏ; mỗi dòng đã bỏ chỉ dùng được một lần.
    """
    if git(root, "rev-parse", "--verify", "--quiet", ref + "^{commit}").returncode:
        raise SystemExit(f"Không tìm thấy {ref} để so danh sách vi phạm")
    if not git(root, "ls-tree", "--name-only", ref, "--", BASELINE).stdout.strip():
        return []
    text = git(root, "show", f"{ref}:{BASELINE}")
    if text.returncode:
        raise SystemExit(f"Không đọc được {BASELINE} ở {ref}")
    old, new = set(baseline_lines(text.stdout)), set(read_baseline(root))
    if not new - old:
        return []
    moved = renames(root, ref)
    folders = moved_folders(moved)
    unused = Counter(identity(line, moved, folders) for line in old - new)
    added = []
    for line in sorted(new - old):
        key = identity(line, {}, {})
        if unused[key]:
            unused[key] -= 1
        else:
            added.append(line)
    return added


def mixed_contract(root, ref):
    """(file contract, file cài đặt) cùng bị sửa so với ref; test và AGENTS.md được đi cùng contract."""
    diff = git(root, "diff", "--name-only", "--no-renames", "-z", f"{ref}...HEAD", "--", ROOT)
    if diff.returncode:
        raise SystemExit(f"Không so được với {ref}: {diff.stderr.strip()}")
    names = list(filter(None, diff.stdout.split("\0")))
    contract = [n for n in names if "contract" in n.split("/")[:-1]]
    other = [n for n in names if n not in contract and "tests" not in n.split("/")[:-1] and basename(n) != "AGENTS.md"]
    return (contract, other) if contract and other else ([], [])


def summary(root):
    repo = Repo(root)
    lines = violations(root)
    folders = {}
    for line in lines:
        rule, rest = line.split(" | ", 1)
        path = rest.split(": ", 1)[0].split(" [")[0]
        folder = path if path not in repo.known and not path.startswith("scripts/") else dirname(path)
        folders.setdefault(folder, Counter())[rule] += 1
    rules = sorted({line.split(" | ", 1)[0] for line in lines})
    print("folder | " + " | ".join(rules) + " | tổng")
    for folder, count in sorted(folders.items()):
        print(folder, *(count[r] for r in rules), sum(count.values()), sep=" | ")
    print("tổng", *(sum(c[r] for c in folders.values()) for r in rules), len(lines), sep=" | ")


def main(argv=None):
    parser = argparse.ArgumentParser(description="Cổng kiểm kiến trúc")
    parser.add_argument("repo", nargs="?", default=str(Path(__file__).resolve().parent.parent))
    parser.add_argument("--against", metavar="REF")
    parser.add_argument("--require-empty", action="store_true")
    for name in ("print", "summary", "review"):
        parser.add_argument("--" + name, action="store_true")
    args = parser.parse_args(argv)
    if not (Path(args.repo) / ROOT).is_dir():
        parser.error(f"không thấy {ROOT}/ trong {args.repo}")
    if args.print:
        print("\n".join(violations(args.repo)))
        return 0
    if args.summary:
        summary(args.repo)
        return 0
    if args.review:
        for f, source in Repo(args.repo).sources.items():
            for line in source.clean.splitlines():
                if ".connect(" in line or ".emit(" in line:
                    print("SOÁT SIGNAL", f, line.strip())
        return 0
    new, gone, repeated, total = compare(args.repo)
    failed = bool(new or gone or repeated)
    for title, lines in (("MỚI", new), (f"ĐÃ HẾT, xóa khỏi {BASELINE}", gone), (f"TRÙNG trong {BASELINE}", repeated)):
        for line in lines:
            print(f"{title}: {line}")
    if args.against:
        added = added_lines(args.repo, args.against)
        for line in added:
            print(f"DANH SÁCH TĂNG so với {args.against}, phải qua owner: {line}")
        failed = failed or bool(added)
        contract, other = mixed_contract(args.repo, args.against)
        if contract:
            mark = "::warning::" if os.environ.get("GITHUB_ACTIONS") else "CẢNH BÁO: "
            print(f"{mark}PR vừa sửa contract/ ({contract[0]}, {len(contract)} file) vừa sửa phần cài đặt "
                  f"({other[0]}, {len(other)} file). Đổi contract cần PR riêng (docs/architecture.md §3).")
    if args.require_empty and total:
        print(f"Danh sách vi phạm phải rỗng trước khi vào master, còn {total}")
        failed = True
    print(f"{'HỎNG' if failed else 'PASS'} cổng kiến trúc: {total} vi phạm, {len(new)} mới, {len(gone)} dòng cần xóa")
    return int(failed)


if __name__ == "__main__":
    sys.exit(main())
