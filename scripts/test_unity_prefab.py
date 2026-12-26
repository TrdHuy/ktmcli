"""Prefab trong test này tự viết, không lấy từ game. Số mong đợi tính tay theo quy tắc RectTransform của Unity."""
import copy
import unittest

from unity_prefab import Prefab, PrefabError, control_characters, layout, prune, rich_text, sprites_of, walk

IMAGE, TEXT = "fe87c0e1cc204ed48ad3b37840f39efc", "f4688fdb7df04437aeb418b961361dc5"
ROW, COLUMN = "30649d3a9faa99c48a7b1166b86bf2a0", "59f8146938fff824cb5fd77236b75775"
GRID, FITTER = "8a8695521f0d02e499659fee002a26c2", "3245ec927659c4140ac4f8d17403cc18"
TOGGLE, BUTTON = "9085046f02f69544eb97fd06b6048fe2", "4e29b1a8efbd4b44bb3f3716e73f07ff"
PROJECT = {"a" * 32: "Scripts/SpriteFromAssetBundle.cs", "b" * 32: "Scripts/UITabPanel.cs", "c" * 32: "Scripts/Clock.cs",
           "1" * 32: "Scripts/UIButtonSprite.cs", "d" * 32: "Box.prefab", "e" * 32: "Outer.prefab"}
COLORS = "\n".join(f"    m_{n}Color: {{r: 1, g: 1, b: 1, a: 1}}" for n in ("Normal", "Pressed", "Disabled"))


class Writer:
    """Ghi prefab YAML: mỗi node chiếm hai id liền nhau (GameObject, RectTransform)."""

    def __init__(self):
        self.next, self.nodes, self.extra = 100, {}, []

    def node(self, name, parent=None, low=(0.5, 0.5), high=None, at=(0, 0), size=(100, 100), pivot=(0.5, 0.5), active=1):
        key = self.next
        self.next += 10
        self.nodes[key] = {"name": name, "parent": parent, "rect": (low, high or low, at, size, pivot), "active": active,
                           "parts": [], "children": []}
        if parent:
            self.nodes[parent]["children"].append(key + 1)
        return key

    def part(self, key, guid, body, enabled=1):
        part = key + 2 + len(self.nodes[key]["parts"])
        self.nodes[key]["parts"].append((part, guid, body, enabled))
        return part

    def text(self):
        def xy(v):
            return f"{{x: {v[0]}, y: {v[1]}}}"

        out = ["%YAML 1.1", "%TAG !u! tag:unity3d.com,2011:"]
        for key, n in self.nodes.items():
            parts = "".join(f"\n  - component: {{fileID: {p}}}" for p in [key + 1] + [p[0] for p in n["parts"]])
            out.append(f"--- !u!1 &{key}\nGameObject:\n  m_Component:{parts}\n  m_Name: {n['name']}\n  m_IsActive: {n['active']}")
            children = "".join(f"\n  - {{fileID: {c}}}" for c in n["children"]) or " []"
            low, high, at, size, pivot = n["rect"]
            out.append(f"--- !u!224 &{key + 1}\nRectTransform:\n  m_GameObject: {{fileID: {key}}}\n"
                       "  m_LocalRotation: {x: -0, y: 0, z: 0, w: 1}\n  m_LocalScale: {x: 1, y: 1, z: 1}\n"
                       f"  m_Children:{children}\n  m_Father: {{fileID: {n['parent'] + 1 if n['parent'] else 0}}}\n"
                       f"  m_AnchorMin: {xy(low)}\n  m_AnchorMax: {xy(high)}\n  m_AnchoredPosition: {xy(at)}\n"
                       f"  m_SizeDelta: {xy(size)}\n  m_Pivot: {xy(pivot)}")
            for part, guid, body, enabled in n["parts"]:
                out.append(f"--- !u!114 &{part}\nMonoBehaviour:\n  m_GameObject: {{fileID: {key}}}\n  m_Enabled: {enabled}\n"
                           f"  m_Script: {{fileID: 11500000, guid: {guid}, type: 3}}\n{body}")
        return "\n".join(out + self.extra) + "\n"


def image(kind=0, color="{r: 1, g: 1, b: 1, a: 1}"):
    return f"  m_Color: {color}\n  m_Sprite: {{fileID: 0}}\n  m_Type: {kind}"


def words(value, style=0, across=1, wrap=1):
    return (f"  m_text: {value}\n  m_fontColor: {{r: 1, g: 1, b: 1, a: 1}}\n  m_fontSize: 30\n  m_fontStyle: {style}\n"
            f"  m_HorizontalAlignment: {across}\n  m_VerticalAlignment: 512\n  m_enableWordWrapping: {wrap}\n"
            "  m_overflowMode: 0\n  m_isRichText: 1\n  m_parseCtrlCharacters: 1")


def group(align=0, gap=0, pad=(0, 0, 0, 0), control=(0, 0), expand=(0, 0)):
    names = ("Left", "Right", "Top", "Bottom")
    return ("  m_Padding:\n" + "\n".join(f"    m_{n}: {v}" for n, v in zip(names, pad)) +
            f"\n  m_ChildAlignment: {align}\n  m_Spacing: {gap}\n  m_ChildForceExpandWidth: {expand[0]}\n"
            f"  m_ChildForceExpandHeight: {expand[1]}\n  m_ChildControlWidth: {control[0]}\n  m_ChildControlHeight: {control[1]}")


def source(name, bundle="Pack/Art.unity3d"):
    return (f"  _BundleDir: {bundle}\n  _AtlasName: Art\n  _SpriteName: {name}\n  _PixelPerfect: 0\n"
            "  _PixelPerfectOnPlay: 0\n  _Scale: 1")


def convert(files, name="Main.prefab", logic=(), canvas=(1000, 500)):
    if isinstance(files, Writer):
        files = {name: files.text()}
    prefab = Prefab(name, files.__getitem__, PROJECT.get)
    tree = layout(prefab, canvas, lambda key: (40, 20), logic)
    return prefab, dict(walk(tree))


class Rects(unittest.TestCase):
    def test_anchor_pivot_and_stretch(self):
        w = Writer()
        root = w.node("Root", low=(0, 0), high=(1, 1), size=(0, 0))
        frame = w.node("Frame", root, size=(600, 400))
        # Neo góc trên phải, pivot giữa: tâm ở (600 - 50, 40) tính từ góc trên trái.
        w.node("Close", frame, low=(1, 1), at=(-50, -40), size=(20, 30))
        # Kéo giãn theo khung, lùi 10 mỗi bên và 5 trên dưới.
        w.node("Fill", frame, low=(0, 0), high=(1, 1), size=(-20, -10))
        # Neo đáy, pivot (0, 0): cạnh dưới cách đáy 7.
        w.node("Foot", frame, low=(0, 0), at=(3, 7), size=(50, 60), pivot=(0, 0))
        # Giãn ngang từ 25% đến 75%, neo mép trên, pivot trên phải.
        w.node("Band", frame, low=(0.25, 1), high=(0.75, 1), at=(4, -6), size=(10, 30), pivot=(1, 1))
        _, tree = convert(w)
        self.assertEqual(tree[""]["rect"], [0, 0, 1000, 500])
        self.assertEqual(tree["Frame"]["rect"], [200, 50, 600, 400])
        self.assertEqual(tree["Frame/Close"]["rect"], [540, 25, 20, 30])
        self.assertEqual(tree["Frame/Fill"]["rect"], [10, 5, 580, 390])
        self.assertEqual(tree["Frame/Foot"]["rect"], [3, 333, 50, 60])
        self.assertEqual(tree["Frame/Band"]["rect"], [144, 6, 310, 30])
        self.assertEqual(tree["Frame/Band"]["anchor"], [0.25, 0, 0.75, 0])
        self.assertEqual(tree["Frame/Close"]["anchor"], [1, 0, 1, 0])

    def test_order_hidden_and_repeated_names(self):
        w = Writer()
        root = w.node("Root")
        for name, active in (("Back", 1), ("Cell", 1), ("Cell", 0), ("A/B", 1)):
            w.node(name, root, active=active)
        _, tree = convert(w)
        self.assertEqual(list(tree), ["", "Back", "Cell", "Cell#2", "A_B"])
        self.assertEqual([key for key, node in tree.items() if node.get("hidden")], ["Cell#2"])


class Groups(unittest.TestCase):
    def test_row_skips_hidden_and_centers(self):
        w = Writer()
        root = w.node("Root", size=(300, 100))
        w.part(root, ROW, group(align=4, gap=10, pad=(20, 0, 0, 0)))
        for name, size, active in (("A", (50, 40), 1), ("Off", (90, 90), 0), ("B", (70, 20), 1)):
            w.node(name, root, size=size, active=active, at=(999, 999))
        _, tree = convert(w)
        # Còn trống 300 - 20 - (50 + 10 + 70) = 150, canh giữa nên bắt đầu ở 20 + 75.
        self.assertEqual(tree["A"]["rect"], [95, 30, 50, 40])
        self.assertEqual(tree["B"]["rect"], [155, 40, 70, 20])
        self.assertNotIn("anchor", tree["A"])

    def test_column_controls_and_expands(self):
        w = Writer()
        root = w.node("Root", size=(300, 200))
        w.part(root, COLUMN, group(gap=20, pad=(10, 30, 5, 15), control=(1, 0), expand=(1, 0)))
        w.node("A", root, size=(1, 40))
        w.node("B", root, size=(1, 60))
        _, tree = convert(w)
        self.assertEqual(tree["A"]["rect"], [10, 5, 260, 40])
        self.assertEqual(tree["B"]["rect"], [10, 65, 260, 60])

    def test_expanded_row_shares_space(self):
        w = Writer()
        root = w.node("Root", size=(300, 100))
        w.part(root, ROW, group(expand=(1, 0)))
        w.node("A", root, size=(50, 10))
        w.node("B", root, size=(100, 10))
        _, tree = convert(w)
        # Dư 150, mỗi ô thêm 75: ô A rộng 125, ô B bắt đầu ở 125.
        self.assertEqual([tree[k]["rect"][0] for k in "AB"], [0, 125])

    def test_grid_with_fixed_rows(self):
        w = Writer()
        root = w.node("Root", size=(500, 200))
        w.part(root, GRID, group().split("\n  m_Spacing")[0] + "\n  m_StartCorner: 0\n  m_StartAxis: 0\n"
               "  m_CellSize: {x: 100, y: 30}\n  m_Spacing: {x: 5, y: 7}\n  m_Constraint: 2\n  m_ConstraintCount: 2")
        for i in range(5):
            w.node(f"C{i}", root)
        _, tree = convert(w)
        # 5 ô chia 2 hàng nên có 3 cột.
        self.assertEqual(tree["C2"]["rect"], [210, 0, 100, 30])
        self.assertEqual(tree["C3"]["rect"], [0, 37, 100, 30])

    def test_fitter_follows_nested_group(self):
        w = Writer()
        root = w.node("Root", size=(300, 300))
        w.part(root, COLUMN, group(align=1, gap=10))
        row = w.node("Row", root, size=(0, 0))
        w.part(row, ROW, group(gap=5))
        w.part(row, FITTER, "  m_HorizontalFit: 2\n  m_VerticalFit: 2")
        w.node("A", row, size=(40, 30))
        w.node("B", row, size=(55, 20))
        w.node("Next", root, size=(50, 50))
        _, tree = convert(w)
        self.assertEqual(tree["Row"]["rect"], [100, 0, 100, 30])
        self.assertEqual(tree["Next"]["rect"], [125, 40, 50, 50])


class Words(unittest.TestCase):
    def read(self, value, **options):
        w = Writer()
        w.part(w.node("Root"), TEXT, words(value, **options))
        prefab, tree = convert(w)
        return prefab, tree[""]["text"]

    def test_yaml_escapes(self):
        self.assertEqual(self.read(r'"Ch\xEDnh x\xE1c \u1EC7"')[1]["value"], "Chính xác ệ")
        self.assertEqual(self.read('"m\\u1ED9t\n    hai"')[1]["value"], "một hai")
        self.assertEqual(self.read("007")[1]["value"], "007")
        self.assertEqual(self.read("yes")[1]["value"], "yes")
        self.assertEqual(self.read("'a: ''b'''")[1]["value"], "a: 'b'")

    def test_control_characters(self):
        self.assertEqual(control_characters(r"a\nb\u0110\\n"), "a\nbĐ\\n")
        self.assertEqual(self.read(r"a\nb")[1]["value"], "a\nb")

    def test_color_tags(self):
        prefab, text = self.read('"<color=yellow>M\\u1ED9t</color> <color=#ff000080>hai<#00f>ba</color></color> b\\u1ED1n"')
        white = [1, 1, 1, 1]
        self.assertEqual(text["value"], "Một haiba bốn")
        self.assertEqual(text["runs"], [["Một", [1, 0.9216, 0.0157, 1]], [" ", white], ["hai", [1, 0, 0, 0.502]],
                                        ["ba", [0, 0, 1, 1]], [" bốn", white]])
        self.assertEqual(prefab.problems, [])

    def test_unknown_tag_is_reported_and_less_than_is_text(self):
        prefab, text = self.read('"a < 5 <sprite=3>"')
        self.assertEqual(prefab.problems, [("", "thẻ chữ <sprite=3>")])
        self.assertEqual(text["value"], "a < 5 ")
        self.assertEqual(rich_text("< 1d", [1, 1, 1, 1]), ([["< 1d", [1, 1, 1, 1]]], []))

    def test_style_and_alignment(self):
        prefab, text = self.read("<color=red>đỏ</color> ừ", style=17, across=4, wrap=0)
        self.assertEqual((text["value"], text["style"], text["align"], text["wrap"]),
                         ("ĐỎ Ừ", ["bold", "upper"], ["right", "middle"], False))
        self.assertEqual(prefab.problems, [])
        self.assertEqual(self.read("a", style=64)[0].problems, [("", "kiểu chữ 64")])


def instance(key, guid, parent, changes):
    rows = "".join(f"    - target: {{fileID: {t}, guid: {guid},\n        type: 3}}\n      propertyPath: {p}\n"
                   f"      value: {v}\n      objectReference: {{fileID: 0}}\n" for t, p, v in changes)
    return (f"--- !u!1001 &{key}\nPrefabInstance:\n  m_Modification:\n    m_TransformParent: {{fileID: {parent}}}\n"
            f"    m_Modifications:\n{rows}    m_RemovedComponents: []\n"
            f"  m_SourcePrefab: {{fileID: 100100000, guid: {guid}, type: 3}}")


def stripped(key, target, guid, owner):
    return (f"--- !u!224 &{key} stripped\nRectTransform:\n  m_CorrespondingSourceObject: {{fileID: {target}, guid: {guid},\n"
            f"    type: 3}}\n  m_PrefabInstance: {{fileID: {owner}}}\n  m_PrefabAsset: {{fileID: 0}}")


class Nested(unittest.TestCase):
    def files(self):
        box = Writer()
        root = box.node("Box", low=(0, 1), size=(120, 120))
        label = box.node("Label", root, low=(0, 0), high=(1, 1), size=(-20, 0))
        self.label = box.part(label, TEXT, words("Trống"))
        self.root, self.icon = root, box.node("Icon", root, size=(48, 60), active=0)
        w = Writer()
        top = w.node("Root", size=(400, 200))
        w.node("Before", top)
        for i, name in enumerate(("Hat", "Belt")):
            w.nodes[top]["children"].append(900 + i)
            w.extra += [instance(800 + i, "d" * 32, top + 1, [
                (root, "m_Name", name), (root + 1, "m_AnchoredPosition.x", 60 + 130 * i),
                (root + 1, "m_AnchoredPosition.y", -60), (self.label, "m_text", '"M\\u0169"'),
                (self.icon, "m_IsActive", i), (424242, "m_text", "đã xóa")]),
                stripped(900 + i, root + 1, "d" * 32, 800 + i)]
        w.nodes[w.node("After", top)]["active"] = 1
        return {"Box.prefab": box.text(), "Main.prefab": w.text()}

    def test_children_and_overrides(self):
        prefab, tree = convert(self.files())
        self.assertEqual([k for k in tree if "/" not in k and k], ["Before", "Hat", "Belt", "After"])
        self.assertEqual(tree["Belt"]["rect"], [130, 0, 120, 120])
        self.assertEqual(tree["Belt/Label"]["text"]["value"], "Mũ")
        self.assertEqual(tree["Belt/Label"]["rect"], [10, 0, 100, 120])
        self.assertTrue(tree["Hat/Icon"]["hidden"])
        self.assertNotIn("hidden", tree["Belt/Icon"])
        self.assertEqual(prefab.problems, [])

    def test_two_levels(self):
        files = self.files()
        w = Writer()
        top = w.node("Root", size=(800, 400))
        w.extra = [instance(700, "e" * 32, top + 1, [(900, "m_SizeDelta.x", 200)])]
        # Id 900 là object rút gọn trong Outer.prefab, trỏ tiếp vào Box.prefab.
        _, tree = convert({**files, "Outer.prefab": files["Main.prefab"], "Main.prefab": w.text()})
        self.assertEqual(tree["Root/Hat"]["rect"][2], 200)
        self.assertEqual(tree["Root/Belt"]["rect"][2], 120)
        self.assertEqual(tree["Root/Hat/Label"]["text"]["value"], "Mũ")

    def test_missing_and_circular(self):
        files = self.files()
        with self.assertRaisesRegex(PrefabError, "f{32}"):
            convert({**files, "Main.prefab": files["Main.prefab"].replace("d" * 32, "f" * 32)})
        with self.assertRaisesRegex(PrefabError, "lồng vòng"):
            convert({"Box.prefab": files["Main.prefab"], "Main.prefab": files["Main.prefab"]})


class Parts(unittest.TestCase):
    def test_unsupported_is_never_silent(self):
        w = Writer()
        root = w.node("Root")
        w.part(root, "c" * 32, "  Speed: 1")
        w.part(w.node("Cut", root), "31a19414c41e5ae4aae2af33fee712f6", "  m_ShowMaskGraphic: 1")
        w.part(w.node("New", root), "9" * 32, "  x: 1")
        w.part(w.node("Tiles", root), IMAGE, image(kind=2))
        w.part(w.node("Unused", root), "9" * 32, "  x: 1", enabled=0)
        prefab, _ = convert(w)
        self.assertEqual(prefab.problems, [("", "Clock"), ("Cut", "Mask"), ("New", "script guid " + "9" * 32),
                                           ("Tiles", "Image kiểu Tiled")])
        prefab, _ = convert(w, logic=("Clock",))
        self.assertNotIn(("", "Clock"), prefab.problems)

    def test_scrolling_list(self):
        def build(axes=(0, 1), pad=(0, 0, 0, 0), **items):
            w = Writer()
            view = w.node("List", w.node("Root"))
            frame = w.node("View", view)
            items = w.node("Items", frame, **items)
            w.part(items, COLUMN, group(gap=6, pad=pad))
            w.part(view, "1aa08ab6e0800fa44ae55d278d1423e3",
                   f"  m_Content: {{fileID: {items + 1}}}\n  m_Viewport: {{fileID: {frame + 1}}}\n"
                   f"  m_Horizontal: {axes[0]}\n  m_Vertical: {axes[1]}")
            return convert(w)

        prefab, tree = build()
        self.assertEqual(prefab.problems, [])
        self.assertEqual(tree["List"]["scroll"], {"content": "List/View/Items", "viewport": "List/View", "axes": [False, True]})
        self.assertEqual(tree["List/View/Items"]["flow"]["gap"], 6)
        # Bật cả hai chiều nhưng phần cuộn vừa khung nhìn thì chỉ có chiều dọc để cuộn.
        prefab, _ = build(axes=(1, 1))
        self.assertEqual(prefab.problems, [])
        for changes in ({"axes": (1, 1), "size": (150, 100)}, {"axes": (1, 0)}, {"pad": (4, 0, 0, 0)}):
            prefab, _ = build(**changes)
            self.assertEqual(prefab.problems, [("List", "ScrollRect không phải danh sách cuộn dọc xếp thành cột, không lề")])

    def test_hold_and_drop(self):
        w = Writer()
        root = w.node("Root")
        board, other = w.node("Board", root), w.node("Other", root)
        w.part(other, IMAGE, image())
        w.node("Spot", board)
        w.node("Junk", other)
        prefab, _ = convert(w)
        tree = layout(prefab, (1000, 500), lambda key: (10, 10))
        prune(tree, hold=("Board",), drop=("Other/Junk",))
        found = dict(walk(tree))
        self.assertEqual(sorted(found), ["", "Board", "Board/Spot", "Other"])
        self.assertTrue(found["Board"]["hold"])
        self.assertNotIn("hold", found["Other"])
        prune(tree, places=("Other",))
        self.assertEqual(found["Other"].keys() & {"rect", "image", "hold"}, {"rect", "hold"})
        with self.assertRaisesRegex(PrefabError, "không có node Missing"):
            prune(tree, drop=("Missing",))

    def test_rotation_scale_and_plain_transform(self):
        w = Writer()
        w.node("Root")
        turned = w.text().replace("m_LocalScale: {x: 1,", "m_LocalScale: {x: 2,").replace("z: 0, w: 1}", "z: 0.7, w: 0.7}")
        prefab, _ = convert({"Main.prefab": turned})
        self.assertEqual([what for _, what in prefab.problems], ["RectTransform xoay", "RectTransform có scale khác 1"])
        with self.assertRaises(PrefabError):
            convert({"Main.prefab": w.text().replace("RectTransform:", "Transform:")})
        with self.assertRaisesRegex(PrefabError, "không phải prefab"):
            convert({"Main.prefab": "version https://git-lfs.github.com/spec/v1\n"})

    def test_images_buttons_tabs(self):
        w = Writer()
        root = w.node("Root")
        head, page = w.node("Head", root), w.node("Page", root, active=0)
        face = w.node("Face", head)
        art = w.part(face, IMAGE, image(kind=1, color="{r: 1, g: 0, b: 0, a: 0.5}"))
        w.part(face, "a" * 32, source('"T\\xEAn 1"'))
        toggle = w.part(head, TOGGLE, "  m_Transition: 1\n  m_Colors:\n" + COLORS + "\n    m_ColorMultiplier: 1\n"
                        f"  m_Interactable: 1\n  m_TargetGraphic: {{fileID: {art}}}\n  graphic: {{fileID: 0}}\n"
                        "  m_Group: {fileID: 0}\n  m_IsOn: 0")
        w.part(root, "b" * 32, f"  UITabHeaders:\n  - TabHeader: {{fileID: {toggle}}}\n    Content: {{fileID: {page}}}\n"
               "    BundleDir: Pack/Art.unity3d\n    TabHeaderNormalSprite: Off\n    TabHeaderActiveSprite: On")
        prefab, tree = convert(w)
        self.assertEqual(prefab.problems, [])
        self.assertEqual(tree["Head/Face"]["image"], {"color": [1, 0, 0, 0.5], "sprite": "Pack/Art/Tên 1", "sliced": True})
        self.assertEqual(tree["Head"]["toggle"]["tint"]["target"], "Head/Face")
        self.assertEqual(tree[""]["tabs"], [{"header": "Head", "content": "Page", "off": "Pack/Art/Off", "on": "Pack/Art/On"}])
        self.assertEqual(sprites_of(tree[""]), {"Pack/Art/Tên 1", "Pack/Art/Off", "Pack/Art/On"})

    def test_button_pictures(self):
        def made(origin):
            w = Writer()
            root = w.node("Root")
            art = w.part(root, "a" * 32, source("Mẫu"))
            w.part(root, IMAGE, image())
            words_part = w.part(w.node("Text", root), TEXT, words("a"))
            w.part(root, BUTTON, "  m_Transition: 0\n  m_Interactable: 1\n  m_TargetGraphic: {fileID: 0}")
            w.part(root, "1" * 32, f"  UIText: {{fileID: {words_part}}}\n  UseOriginColor: {origin}\n  UISprite: {{fileID: {art}}}\n"
                   "  _BundleDir: Pack/Art.unity3d\n  _NormalSpriteName: Send\n  _DisabledSpriteName: Send_Off")
            return convert(w)

        prefab, tree = made(1)
        self.assertEqual(prefab.problems, [])
        self.assertEqual(tree[""]["button"], {"swap": {"target": "", "normal": "Pack/Art/Send", "disabled": "Pack/Art/Send_Off"}})
        self.assertEqual(sprites_of(tree[""]), {"Pack/Art/Mẫu", "Pack/Art/Send", "Pack/Art/Send_Off"})
        self.assertEqual(made(0)[0].problems, [("", "UIButtonSprite đổi màu chữ")])

    def test_text_sized_by_content_needs_font(self):
        w = Writer()
        root = w.node("Root", size=(80, 40))
        w.part(root, TEXT, words("a"))
        w.part(root, FITTER, "  m_HorizontalFit: 2\n  m_VerticalFit: 0")
        prefab, tree = convert(w)
        self.assertEqual(prefab.problems, [("", "kích thước co theo chữ")])
        self.assertEqual(tree[""]["rect"][2:], [80, 40])

    def test_reading_does_not_change_the_source(self):
        files = Nested().files()
        before = copy.deepcopy(files)
        self.assertEqual(convert(files)[1], convert(files)[1])
        self.assertEqual(files, before)


if __name__ == "__main__":
    unittest.main()
