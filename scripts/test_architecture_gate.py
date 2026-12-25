"""Kiểm cổng kiến trúc bằng cây thư mục mẫu: mỗi luật có ca đúng và ca sai."""
import contextlib
import io
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest import mock

import architecture_gate as gate

EXPORT = '[preset.0]\nname="Android"\nexclude_filter="%s"\n[preset.0.options]\n'
SCRIPT = "extends RefCounted\n"
MODULES = ("client/src", "client/src/game", "client/src/game/quest", "client/src/ui", "client/src/flow", "client/src/infra",
           "client/libs/geo/src", "client/libs/geo/src/grid", "client/libs/store/src")

# Cây đúng: mọi loại tham chiếu, khai báo và IO được phép.
GOOD = {
    "client/project.godot": '[application]\nrun/main_scene="res://app/main.tscn"\n',
    "client/export_presets.cfg": EXPORT % "*/tests/*,app/check.gd",
    "scripts/export_web.py": 'rule = "*/tests/*,app/check.gd"\nexclude_filter = rule\n',
    "client/app/main.tscn": '[ext_resource type="Script" path="main.gd" id="1"]\n',
    "client/app/main.gd": 'extends Node\nconst App = preload("../src/module.gd")\n',
    "client/app/check.gd": 'extends SceneTree\nconst Flow = preload("../tests/journey.gd")\n',
    "client/tests/journey.gd": SCRIPT + 'const App = preload("../src/module.gd")\n'
                               'const Geo = preload("../libs/geo/src/module.gd")\nconst Help = preload("helper.gd")\n',
    "client/tests/helper.gd": SCRIPT,
    "client/src/client_app.gd": SCRIPT + 'const Game = preload("game/module.gd")\nconst Ui = preload("ui/module.gd")\n'
                                'const Geo = preload("../libs/geo/src/module.gd")\n',
    "client/src/game/field.gd": 'extends "base.gd"\nconst Quest = preload("quest/module.gd")\n'
                                '# get_parent() và preload("../ui/view.gd") trong chú thích\n'
                                'func load(path): return path\nfunc open(): return load(name)\n',
    "client/src/game/base.gd": SCRIPT,
    "client/src/game/glow.gdshader": '#include "part.gdshader"\n',
    "client/src/game/part.gdshader": "shader_type canvas_item;\n",
    "client/src/game/tests/field.gd": SCRIPT + 'const Field = preload("../field.gd")\nconst Help = preload("helper.gd")\n'
                                      'const Quest = preload("../quest/module.gd")\nvar file = FileAccess\n',
    "client/src/game/tests/helper.gd": SCRIPT,
    "client/src/game/quest/module.gd":
        'extends RefCounted\nconst Quests = preload("contract/quests.gd")\n'
        'static func make(config: Dictionary = {}) -> Quests:\n\treturn preload("quests.gd").new(\n\t\tconfig)\n'
        'static func scene(): return preload("quests.tscn").instantiate()\n',
    "client/src/game/quest/quests.gd": 'extends "contract/quests.gd"\n',
    "client/src/game/quest/quests.tscn": "[gd_scene format=3]\n",
    "client/src/game/quest/contract/quests.gd":
        '@abstract\nextends RefCounted\n## Chú thích\nconst Row = preload("row.gd")\n'
        'const Geo = preload("../../../../libs/geo/src/module.gd")\n'
        'enum State {\n\tNEW,\n\tDONE,\n}\n@abstract func open(id: int) -> bool\n@abstract\nfunc close() -> void\n'
        '@abstract class Port extends RefCounted:\n\t@abstract func send(row: Row) -> void\n',
    "client/src/game/quest/contract/row.gd":
        'extends RefCounted\nclass Cell:\n\tvar at := Vector2(1, 2)\nvar id := 0\nvar tags: Array[String] = []\n'
        'var cell := Cell.new()\nconst LIMIT := 4\n',
    "client/src/infra/files.gd": SCRIPT + 'var file = FileAccess.open("user://a", 1)\nvar url := "https://example.test"\n',
    "client/libs/geo/src/path.gd": SCRIPT + 'const Grid = preload("grid/module.gd")\n',
}


def write(root, files):
    for name, text in files.items():
        path = Path(root, name)
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")


def tree(root, extra=None):
    for module in MODULES:
        write(root, {f"{module}/AGENTS.md": "", f"{module}/module.gd": SCRIPT, f"{module}/contract/api.gd": SCRIPT,
                     f"{module}/tests/unit.gd": SCRIPT})
    write(root, GOOD)
    write(root, extra or {})


# (hàm kiểm, file sai, các dòng vi phạm mới phải đúng bằng danh sách này)
G = "client/src/game/"
BAD = [
    (gate.check_layout, {"client/game/x.gd": SCRIPT}, [
        "0-bo-cuc | client/game: folder ngoài app/, src/, libs/, tests/",
        "0-bo-cuc | client/game/x.gd: chưa nằm đúng chỗ trong bố cục"]),
    (gate.check_layout, {"client/main.gd": SCRIPT}, ["0-bo-cuc | client/main.gd: chưa nằm đúng chỗ trong bố cục"]),
    (gate.check_layout, {"client/app/flow.gd": SCRIPT}, ["0-bo-cuc | client/app/flow.gd: chưa nằm đúng chỗ trong bố cục"]),
    (gate.check_layout, {"client/libs/geo/loose.gd": SCRIPT},
     ["0-bo-cuc | client/libs/geo/loose.gd: chưa nằm đúng chỗ trong bố cục"]),
]


def edge(src, text, dst, why):
    BAD.append((gate.check_references, {src: text}, [f"1-tham-chieu | {src}: {dst} ({why})"]))


def load(path):
    return SCRIPT + f'const X = preload("{path}")\n'


edge(G + "x.gd", load("quest/quests.gd"), G + "quest/quests.gd", "phần bên trong của module con")
edge(G + "x.gd", load("quest/contract/row.gd"), G + "quest/contract/row.gd", "phần bên trong của module con")
edge("client/src/x.gd", load("game/quest/module.gd"), G + "quest/module.gd", "module cháu")
edge(G + "x.gd", load("../ui/module.gd"), "client/src/ui/module.gd", "module khác nhánh")
edge(G + "quest/x.gd", load("../module.gd"), G + "module.gd", "module con gọi tổ tiên")
edge(G + "quest/x.gd", load("../contract/api.gd"), G + "contract/api.gd", "module con gọi tổ tiên")
edge(G + "x.gd", 'extends "../ui/module.gd"\n', "client/src/ui/module.gd", "module khác nhánh")
edge(G + "x.gd", SCRIPT + 'var x = load("../ui/module.gd")\n', "client/src/ui/module.gd", "module khác nhánh")
edge(G + "x.gd", SCRIPT + 'var x = ResourceLoader.load("../ui/module.gd", "Script")\n', "client/src/ui/module.gd",
     "module khác nhánh")
edge(G + "x.tscn", '[ext_resource type="Script" path="../ui/module.gd" id="1"]\n', "client/src/ui/module.gd", "module khác nhánh")
edge(G + "x.tres", '[ext_resource type="Script" path="../ui/module.gd" id="1"]\n', "client/src/ui/module.gd", "module khác nhánh")
edge("client/src/ui/x.gdshader", '#include "../game/part.gdshader"\n', G + "part.gdshader", "module khác nhánh")
edge(G + "contract/x.gd", load("../field.gd"), G + "field.gd",
     "contract chỉ dùng contract cùng module hoặc module.gd của thư viện")
edge(G + "contract/x.gd", load("../quest/module.gd"), G + "quest/module.gd",
     "contract chỉ dùng contract cùng module hoặc module.gd của thư viện")
edge(G + "x.gd", load("../../libs/geo/src/path.gd"), "client/libs/geo/src/path.gd", "không phải src/module.gd của thư viện")
edge(G + "x.gd", load("../../libs/geo/src/grid/module.gd"), "client/libs/geo/src/grid/module.gd",
     "không phải src/module.gd của thư viện")
edge("client/libs/geo/src/x.gd", load("../../store/src/module.gd"), "client/libs/store/src/module.gd",
     "thư viện phải độc lập hoàn toàn")
edge("client/libs/geo/src/x.gd", load("../../../src/module.gd"), "client/src/module.gd", "thư viện phải độc lập hoàn toàn")
edge("client/libs/geo/src/contract/x.gd", load("../../../store/src/module.gd"), "client/libs/store/src/module.gd",
     "contract chỉ dùng contract cùng module hoặc module.gd của thư viện")
edge("client/app/main.gd", load("../src/game/module.gd"), G + "module.gd", "app/ chỉ gọi src/module.gd")
edge("client/app/main.gd", load("../libs/geo/src/module.gd"), "client/libs/geo/src/module.gd", "app/ chỉ gọi src/module.gd")
edge("client/app/main.gd", load("check.gd"), "client/app/check.gd", "check.gd chỉ để chạy test")
edge("client/app/main.gd", load("../tests/helper.gd"), "client/tests/helper.gd", "file test")
edge(G + "x.gd", load("tests/helper.gd"), G + "tests/helper.gd", "file test")
edge(G + "tests/x.gd", load("../quest/quests.gd"), G + "quest/quests.gd", "phần bên trong của module con")
edge("client/tests/x.gd", load("../src/game/module.gd"), G + "module.gd",
     "client/tests chỉ gọi src/module.gd hoặc module.gd của thư viện")
edge("client/src/x.gd", load("../app/main.gd"), "client/app/main.gd", "module khác nhánh")

UNREAD = f"1-tham-chieu | {G}x.%s: lệnh nạp hoặc script nhúng không đọc tĩnh được"
BAD += [
    (gate.check_references, {G + "x.gd": load("res://src/game/field.gd")}, [f"1-tuong-doi | {G}x.gd: res://src/game/field.gd"]),
    (gate.check_references, {G + "x.gd": SCRIPT + 'const PATH := "res://src/game/field.gd"\n'},
     [f"1-tuong-doi | {G}x.gd: res://src/game/field.gd"]),
    (gate.check_references, {G + "x.gd": load("gone.gd")}, [f"1-tham-chieu | {G}x.gd: gone.gd không có trong client/"]),
    (gate.check_references, {G + "x.gd": load("uid://abc")},
     [f"1-tham-chieu | {G}x.gd: uid://abc không kiểm được, dùng đường tương đối"]),
    (gate.check_references, {G + "x.gd": SCRIPT + "var x = load(path)\n"}, [UNREAD % "gd"]),
    (gate.check_references, {G + "x.gd": SCRIPT + 'var x = load("../ui/" + name)\n'}, [UNREAD % "gd"]),
    (gate.check_references, {G + "x.tscn": '[ext_resource type="Script" uid="uid://abc" id="1"]\n'}, [UNREAD % "tscn"]),
    (gate.check_references, {G + "x.tscn": '[sub_resource type="GDScript" id="1"]\n'}, [UNREAD % "tscn"]),
    (gate.check_structure, {"client/src/new/x.gd": SCRIPT},
     [f"2-cau-truc | client/src/new: thiếu {need}" for need in ("AGENTS.md", "contract/", "module.gd", "tests/")]),
    (gate.check_structure, {"client/libs/geo/src/new/x.gd": SCRIPT},
     [f"2-cau-truc | client/libs/geo/src/new: thiếu {need}" for need in ("AGENTS.md", "contract/", "module.gd", "tests/")]),
    (gate.check_globals, {G + "x.gd": "class_name Field\n"}, [f"4-toan-cuc | {G}x.gd: class_name"]),
    (gate.check_globals, {G + "x.gd": SCRIPT + "var x = get_parent()\n"}, [f"4-toan-cuc | {G}x.gd: get_parent"]),
    (gate.check_globals, {G + "x.gd": SCRIPT + 'var x = $"../Hud"\n'}, [f'4-toan-cuc | {G}x.gd: $"..']),
    (gate.check_globals, {G + "x.gd": SCRIPT + "var x = get_tree().current_scene\n"},
     [f"4-toan-cuc | {G}x.gd: get_tree().current_scene"]),
    (gate.check_globals, {"client/project.godot": '[autoload]\nBus="*res://src/game/base.gd"\n'},
     ["4-toan-cuc | client/project.godot: Autoload Bus"]),
    (gate.check_export, {"client/export_presets.cfg": EXPORT % "tests/*,app/check.gd"}, [
        "6-export | client/export_presets.cfg [Android]: bản export còn chứa tests/ của module",
        "6-export | client/export_presets.cfg [Android]: bản export còn chứa tests/ của thư viện",
        ] + sorted(f"6-export | client/export_presets.cfg [Android]: bản export còn chứa {m}/tests/" for m in MODULES)),
    (gate.check_export, {"client/export_presets.cfg": EXPORT % "*/tests/*"},
     ["6-export | client/export_presets.cfg [Android]: bản export còn chứa app/check.gd"]),
    (gate.check_export, {"scripts/export_web.py": 'exclude_filter = "*/tests/*,check.gd"\n'},
     ["6-export | scripts/export_web.py: bản export còn chứa app/check.gd"]),
    (gate.check_contract, {G + "contract/x.tscn": ""}, [f"3-contract | {G}contract/x.tscn: contract/ chỉ chứa file .gd"]),
]
for area, line, token in (("game", 'var x = FileAccess.open("a", 1)', "FileAccess"), ("ui", "var x = HTTPRequest.new()", "HTTPRequest"),
                          ("flow", 'var x = "user://a"', "user://"), ("flow", "var x = StreamPeerTCP.new()", "StreamPeer"),
                          ("game", "var x = KtmTransport.new()", "KtmTransport"), ("ui", 'var x = "https://a.test"', "https://")):
    BAD.append((gate.check_io, {f"client/src/{area}/x.gd": SCRIPT + line + "\n"}, [f"5-io | client/src/{area}/x.gd: {token}"]))
for text, name in (("func f():\n\treturn 1\n", "func f"), ("static func f(): return 1\n", "static func f"),
                   ("signal done\n", "signal done"), ("static var x := 1\n", "static var x"), ("var x := compute(\n", "var x"),
                   ("var x := compute()\n", "var x"), ("var x: int:\n\tget: return 1\n", "var x"),
                   ("var x: int: get = read\n", "var x"), ("var x := func(): return 1\n", "var x"),
                   ("@abstract class P:\n\tvar x := 1\n", "var x"), ("class P:\n\tfunc f():\n\t\tpass\n\tvar x := 1\n", "func f")):
    BAD.append((gate.check_contract, {G + "contract/x.gd": SCRIPT + text}, [f"3-contract | {G}contract/x.gd: {name}"]))
BAD.append((gate.check_contract, {G + "contract/x.gd": "@abstract\nextends RefCounted\nvar x := 1\n"},
            [f"3-contract | {G}contract/x.gd: var x"]))
for text, name in (("var x := 1\n", "var x"), ("const X := 1\n", "const X"), ('const X = preload("field.gd")\n', "const X"),
                   ("signal done\n", "signal done"), ("func make(): return Field.new()\n", "func make"),
                   ("static func make(c):\n\tif c: return Field.new()\n\treturn null\n", "static func make"),
                   ("static func make(): return 1\n", "static func make"),
                   ("static func make(): return Field.new().open()\n", "static func make"),
                   ("static func make(): return Field.new(func(): pass)\n", "static func make")):
    BAD.append((gate.check_door, {G + "module.gd": SCRIPT + text}, [f"3-cua | {G}module.gd: {name}"]))


class RuleTest(unittest.TestCase):
    def found(self, extra=None):
        with tempfile.TemporaryDirectory() as root:
            tree(root, extra)
            return gate.violations(root)

    def test_good_tree(self):
        self.assertEqual(self.found(), [])

    def test_bad_cases(self):
        for rule, files, expected in BAD:
            with self.subTest(rule=rule.__name__, expected=expected[0]):
                found = self.found(files)
                own = [line for line in found if line in expected or line.split(" ")[0] == expected[0].split(" ")[0]]
                self.assertEqual(sorted(own), sorted(expected))
                # Bỏ luật thì ca sai không còn bị bắt.
                with mock.patch.object(gate, "RULES", [r for r in gate.RULES if r is not rule]):
                    self.assertFalse(set(expected) & set(self.found(files)))

    def test_every_rule_has_a_bad_case(self):
        self.assertEqual({rule for rule, _, _ in BAD}, set(gate.RULES))

    def test_old_layout_is_reported_by_module(self):
        found = self.found({"client/main.gd": SCRIPT + 'const F = preload("res://game/field.gd")\n',
                            "client/game/field.gd": SCRIPT + 'const M = preload("res://ui/view.gd")\n',
                            "client/ui/view.gd": SCRIPT})
        self.assertIn("1-tham-chieu | client/main.gd: client/game/field.gd (phần bên trong của module con)", found)
        self.assertIn("1-tham-chieu | client/game/field.gd: client/ui/view.gd (module khác nhánh)", found)
        self.assertIn("2-cau-truc | client/game: thiếu module.gd", found)

    def test_key_does_not_depend_on_line_numbers(self):
        text = load("../ui/module.gd")
        self.assertEqual(self.found({G + "x.gd": text}), self.found({G + "x.gd": "\n\n# dời xuống\n" + text}))


class BaselineTest(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = folder.name
        tree(self.root, {G + "x.gd": load("../ui/module.gd")})
        self.git("init", "-q", "-b", "main")
        self.commit()

    def git(self, *args):
        subprocess.run(["git", "-C", self.root, "-c", "user.name=t", "-c", "user.email=t@example.test", *args],
                       check=True, capture_output=True)

    def commit(self):
        self.git("add", "-A")
        self.git("commit", "-q", "--allow-empty", "-m", "x")

    def baseline(self, extra=()):
        lines = ["# chú thích", *gate.violations(self.root), *extra]
        write(self.root, {gate.BASELINE: "\n".join(lines) + "\n"})

    def run_gate(self, *args):
        out = io.StringIO()
        with contextlib.redirect_stdout(out), mock.patch.dict("os.environ", {"GITHUB_ACTIONS": "true"}):
            code = gate.main([self.root, *args])
        return code, out.getvalue()

    def test_new_and_stale_lines_fail(self):
        code, out = self.run_gate()
        self.assertEqual(code, 1)
        self.assertIn("MỚI: 1-tham-chieu", out)
        self.baseline()
        self.assertEqual(self.run_gate()[0], 0)
        self.assertEqual(self.run_gate("--require-empty")[0], 1)
        Path(self.root, G + "x.gd").unlink()
        code, out = self.run_gate()
        self.assertEqual(code, 1)
        self.assertIn("ĐÃ HẾT", out)
        self.baseline()
        self.assertEqual(self.run_gate("--require-empty")[0], 0)

    def test_repeated_line_fails(self):
        self.baseline(gate.violations(self.root))
        code, out = self.run_gate()
        self.assertEqual(code, 1)
        self.assertIn("TRÙNG", out)

    def test_list_may_not_grow(self):
        self.baseline()
        self.commit()
        self.assertEqual(self.run_gate("--against", "HEAD^1")[0], 0)      # lần đầu: đích chưa có danh sách
        write(self.root, {G + "y.gd": load("../ui/module.gd")})
        self.baseline()
        self.commit()
        self.assertEqual(self.run_gate()[0], 0)
        code, out = self.run_gate("--against", "HEAD^1")
        self.assertEqual(code, 1)
        self.assertIn("DANH SÁCH TĂNG", out)
        Path(self.root, G + "y.gd").unlink()
        self.baseline()
        self.commit()
        self.assertEqual(self.run_gate("--against", "HEAD^1")[0], 0)      # giảm thì được

    def test_unknown_ref_fails(self):
        self.baseline()
        with self.assertRaises(SystemExit):
            self.run_gate("--against", "khong-co")

    def test_contract_mixed_with_code_warns(self):
        self.baseline()
        self.commit()
        contract = {G + "contract/api.gd": SCRIPT + "var id := 0\n", G + "AGENTS.md": "x", G + "tests/unit.gd": SCRIPT + "\n"}
        write(self.root, contract)
        self.commit()
        self.assertNotIn("::warning::", self.run_gate("--against", "HEAD^1")[1])
        write(self.root, {G + "contract/api.gd": SCRIPT, G + "base.gd": SCRIPT + "\n"})
        self.commit()
        code, out = self.run_gate("--against", "HEAD^1")
        self.assertEqual(code, 0)
        self.assertIn("::warning::", out)

    def test_ignored_files_are_not_checked(self):
        write(self.root, {".gitignore": "/client/src/infra/bin/\n", "client/src/infra/bin/lib.so": ""})
        self.assertFalse([line for line in gate.violations(self.root) if "infra/bin" in line])


if __name__ == "__main__":
    unittest.main()
