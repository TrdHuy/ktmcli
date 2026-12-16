"""Add the pinned presentation methods to the item test assembly."""
from pathlib import Path
import shutil

from inputs import read


def add_panel_sources(folder, methods, util, conversion):
    def method(source, declaration):
        start = source.index(declaration)
        return source[start:source.index("\n        }", start) + 10]

    methods.append(method(util, "internal static GoodsData ApplyBagItemNotification("))
    for name in ("GetMoneyName", "GetDisplayMoney"):
        methods.append(method(conversion, "public static string "+name+"("))
    source = read("Client", "Assets/Scripts/FSPlay/GameEngine/Logic/Global.cs").decode("utf-8-sig")
    (folder / "Replace.cs").write_text(
        "static partial class Global {\n" + method(source, "public static string StringReplaceAll(") + "\n}")
    shutil.copy(Path(__file__).parent / "reference/Panels.cs", folder)
