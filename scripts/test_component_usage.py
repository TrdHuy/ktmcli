import unittest

from component_usage import BASE, references


class Usage(unittest.TestCase):
    def test_serialized_and_runtime_links(self):
        guid = b"f" * 32
        source = BASE + "AnimatedSprite.cs"
        rows = [
            (source + ".meta", b"guid: " + guid),
            (source, b"class AnimatedSprite {}"),
            ("UI.cs", b"class UIAnimatedSprite {}"),
            ("Game.cs", b'GetComponent("AnimatedSprite")'),
            ("Map.prefab", b"m_Script: {guid: " + guid.upper() + b"}"),
        ]
        self.assertEqual(references(rows, ["AnimatedSprite"]),
                         {"AnimatedSprite": {"Game.cs", "Map.prefab"}})

    def test_missing_guid_is_not_zero_usage(self):
        with self.assertRaises(ValueError):
            references([], ["AnimatedSprite"])


if __name__ == "__main__":
    unittest.main()
