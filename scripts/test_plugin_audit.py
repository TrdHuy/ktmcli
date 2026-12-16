import tempfile
import unittest
from pathlib import Path

from plugin_audit import (
    PREFIX,
    SCRIPT,
    SHARP,
    extra_edges,
    proposal,
    verify_plugins,
    zip_paths,
)


class Audit(unittest.TestCase):
    def test_zip_call_graph_ignores_comments_strings_and_enum_values(self):
        entries = {
            SCRIPT
            + "Map.cs": b"// KTZipFileManager.CompressDirectory()\nKTZipFileManager.UnZipFile(a,b);",
            SCRIPT + "MainGame.cs": b"ZipStrings.CodePage=0;",
            SHARP + "Input.cs": b"class ZipInputStream { Cursor data; }",
            SHARP + "Encoding.cs": b"class ZipStrings {}",
            SHARP
            + "Entry.cs": b"class ZipEntry { Mode m=Mode.Other; } enum Mode {Other}",
            SHARP
            + "Cursor.cs": b'class Cursor { ZipInputStream parent; string x="Other"; }',
            SHARP + "Output.cs": b"class Other {}",
        }
        paths, calls = zip_paths(entries)
        self.assertEqual(calls, [(SCRIPT + "Map.cs", 2, "UnZipFile")])
        self.assertEqual(paths[SHARP + "Cursor.cs"], "ZipInputStream > Cursor")
        self.assertIn(SHARP + "Encoding.cs", paths)
        self.assertNotIn(SHARP + "Output.cs", paths)
        self.assertEqual(proposal(SHARP + "Output.cs", paths)[0], "NO_USE_FOUND")

    def test_writer_call_requires_review(self):
        with self.assertRaisesRegex(ValueError, "ZIP entry"):
            zip_paths({SCRIPT + "App.cs": b"KTZipFileManager.CompressDirectory(root);"})

    def test_binding_sources_and_dynamic_names(self):
        data = {
            "Assets/A.mat": b"m_Shader: {guid: " + b"a" * 32 + b"}",
            PREFIX + "x.shader.meta": b"guid: " + b"a" * 32,
            SCRIPT
            + "X.cs": b"/* GetComponent() */\nResources.Load<GameObject>(path);\nLoadAsset(name);",
            "Assets/External.dll": "MoonSharp.Interpreter".encode("utf-16le"),
            "Assets/Test.asmdef": b'{"name":"Tests","references":["Elringus.SpriteGlow.Runtime"]}',
        }
        edges = extra_edges(data)
        self.assertIn(("Assets/A.mat", 1, "guid", PREFIX + "x.shader"), edges)
        self.assertIn((SCRIPT + "X.cs", 2, "generic", "Resources.Load"), edges)
        self.assertIn((SCRIPT + "X.cs", 3, "lookup", "LoadAsset"), edges)
        self.assertNotIn((SCRIPT + "X.cs", 1, "lookup", "GetComponent"), edges)
        self.assertIn(("Assets/External.dll", 0, "binary-name", "MoonSharp"), edges)
        self.assertIn(
            (
                "Assets/Test.asmdef",
                0,
                "assembly-reference",
                "Elringus.SpriteGlow.Runtime",
            ),
            edges,
        )

    def test_joystick_and_unknown_packages(self):
        prefix = PREFIX + "Joystick Pack/Scripts/"
        self.assertEqual(proposal(prefix + "Editor/JoystickEditor.cs", {})[1], "editor")
        self.assertEqual(
            proposal(prefix + "Joysticks/FixedJoystick.cs", {})[1], "sample"
        )
        self.assertEqual(
            proposal(prefix + "Joysticks/FloatingJoystick.cs", {})[0], "GODOT"
        )
        with self.assertRaisesRegex(ValueError, "Unreviewed"):
            proposal(PREFIX + "Unknown/Extra.cs", {})

    def test_stale_inventory(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "plugins.tsv"
            path.write_text(
                "plugin\tsource\tblob\nX\tAssets/Plugins/X/Main.cs\told\n",
                encoding="utf-8",
            )
            with self.assertRaisesRegex(ValueError, "Stale plugins"):
                verify_plugins({PREFIX + "X/Main.cs": "new"}, path)


if __name__ == "__main__":
    unittest.main()
