import unittest
from migration import audit, classify, changes


class MigrationTests(unittest.TestCase):
    def setUp(self):
        self.tree = {
            "Assets/Scripts/FSPlay/Drawing/Point.cs": "abc",
            "Assets/Tests/test.cs": "def",
            "Assets/example.prefab": "a",
        }
        self.item = [
            "Assets/Scripts/FSPlay/Drawing/Point.cs",
            "abc",
            "PARTIAL",
            "client/app/main.gd",
            "1",
            "client/app/main.tscn",
        ]

    def test_missing_stays_pending(self):
        rows = audit(self.tree, [self.item])
        self.assertEqual([r[2] for r in rows], ["PARTIAL", "TODO", "TODO"])
        self.assertEqual(classify(self.item[0]), "M1")
        self.assertEqual(classify("Assets/Scripts/FSPlay/KiemVu/Main.cs"), "M12")
        self.assertEqual(classify("Assets/Scripts/Server/Data/X.cs"), "M2")

    def test_duplicate(self):
        with self.assertRaises(ValueError):
            audit(self.tree, [self.item, self.item])

    def test_invalid(self):
        for index, value in [
            (0, "missing"),
            (1, "old"),
            (2, "VERIFIED"),
            (3, "../outside"),
            (3, "client/nothing.gd"),
            (4, ""),
            (5, ""),
        ]:
            with self.subTest(value=value), self.assertRaises(ValueError):
                audit(self.tree, [self.item[:index] + [value] + self.item[index + 1 :]])

    def test_drift(self):
        self.assertEqual(
            changes({"A": "x", "B": "z"}, {"A": "v", "C": "x"}),
            [("changed", "A"), ("deleted", "B"), ("added", "C")],
        )

    def test_unclassified_script(self):
        with self.assertRaises(ValueError):
            classify("Assets/Scripts/Other/X.cs")


if __name__ == "__main__":
    unittest.main()
