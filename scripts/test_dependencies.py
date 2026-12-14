import tempfile
import unittest
from pathlib import Path

from dependencies import index, packages


class DependencyTests(unittest.TestCase):
    key = b"1"*32
    meta = b"fileFormatVersion: 2\nguid: "+key+b"\n"
    doc = b"%YAML 1.1\n  m_Script: {fileID: 11500000, guid: "+key+b", type: 3}\n"

    def test_example_cannot_override_assets(self):
        entries = [
            ("Assets/Plugins/Joystick Pack/FloatingJoystick.cs.meta", self.meta),
            ("MobilePostProcess/Demo.cs.meta",self.meta),
            ("Assets/Resources/Pad.prefab",self.doc),
            ("MobilePostProcess/Example/Main.unity",self.doc),
        ]
        scenes,links,hits,_ = index(entries)
        self.assertEqual([s[0] for s in scenes],["game","sample"])
        self.assertEqual(links[0][-1],"Assets/Plugins/Joystick Pack/FloatingJoystick.cs")
        self.assertEqual(links[1][-1],"MobilePostProcess/Demo.cs")
        self.assertEqual(len(hits),1)

    def test_repeated_guid_in_same_scope(self):
        with self.assertRaises(ValueError):
            index([("Assets/A.meta",self.meta),("Assets/B.meta",self.meta)])

    def test_unresolved_links_are_counted(self):
        scenes,links,_,_ = index([("Assets/Scenes/Main.unity",self.doc)])
        self.assertEqual(scenes[0][-1],1)
        self.assertEqual(links[0][-1],"UNRESOLVED")

    def test_lockfile_version_controls_package_lookup(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            file = root/"org.example@1.0.0/Image.cs.meta"
            file.parent.mkdir()
            file.write_bytes(self.meta)
            self.assertFalse(packages(root,{"org.example":{"version":"2.0.0"}}))
            self.assertIn(self.key,packages(root,{"org.example":{"version":"1.0.0"}}))

    def test_token_boundaries(self):
        _,_,hits,_ = index([("Assets/Scripts/Test.cs",b"UIJoyStick // MoonSharp\nJoystick pad;")])
        self.assertEqual([h[-1] for h in hits],["Joystick"])


if __name__=="__main__":
    unittest.main()
