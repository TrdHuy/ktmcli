import unittest
from plugin_reach import inspect, ROOT_PATH


class Reach(unittest.TestCase):
    def test_forward_reference_and_binary(self):
        guid = b"b"*32
        totals, hits = inspect([
            ("a.prefab", b"m_Script: {guid: "+guid+b"}"),
            ("reader.dll", "MoonSharp.Interpreter".encode("utf-16le")),
            (ROOT_PATH+"Base.cs", b"namespace MoonSharp {}"),
            (ROOT_PATH+"Base.cs.meta", b"guid: "+guid),
        ])
        self.assertEqual(hits,[("a.prefab",1,"guid"),("reader.dll",0,"name")])
        self.assertEqual(totals["guids"],1)
        self.assertEqual(totals["sources"],1)

    def test_dynamic_calls_are_candidates(self):
        _,hits = inspect([("client.cs", b'var value=Type.GetType(key);\ncode.DoString(script);'),
                          ("config.xml", b'<row file="script.lua"/>'),
                          ("a.luac", b"")])
        self.assertEqual(hits,[("a.luac",0,"script"),("client.cs",1,"dynamic:Type.GetType"),
                               ("client.cs",2,"dynamic:DoString"),("config.xml",1,"script-reference")])


if __name__=="__main__":
    unittest.main()
