"""Compile only the pinned helpers needed by the original route scene."""
from pathlib import Path

from inputs import read


def scene_helpers(folder):
    methods = []
    for name, signatures in {
        "Conversion": ["Vector2 WorldPositionToGridPosition", "Vector2 GridPositionToWorldPosition"],
        "Map": ["bool HasPath", "Vector2 FindLinearNoObsPoint", "bool FindLinearNoObsPoint", "bool Bresenham", "List<ANode> GetLinearPath", "Point GetRandomNoObsPointAroundPos"],
    }.items():
        file = f"Assets/Scripts/FSPlay/KiemVu/Logic/Global/KTGlobal_{name}.cs"
        lines = read("Client", file).decode("utf-8-sig").splitlines()
        for signature in signatures:
            [start] = [i for i,line in enumerate(lines) if f"static {signature}(" in line]
            indent = lines[start][:len(lines[start])-len(lines[start].lstrip())]
            end = lines.index(indent + "}", start)
            methods.extend(lines[start:end+1])
    (folder / "SceneMethods.cs").write_text(
        "using System; using System.Collections.Generic; using Server.Tools.AStarEx; "
        "using FSPlay.Drawing; using FSPlay.GameEngine.Logic; using UnityEngine;\n"
        "namespace FSPlay.KiemVu { public static partial class KTGlobal {\n"
        + "\n".join(methods) + "\n}}\n"
    )


def enum_types(folder, names):
    source = read("Client", "Assets/Scripts/FSPlay/KiemVu/Entities/Enumerations.cs")
    lines = source.decode("utf-8-sig").splitlines()
    result = []
    for enum in names:
        [start] = [i for i, line in enumerate(lines) if line.strip() == "public enum " + enum]
        stop = next(i for i in range(start+1,len(lines)) if lines[i].rstrip() in ("        }","        };"))
        result.extend(lines[start:stop+1])
    (folder / "ItemKeys.cs").write_text(
        "namespace FSPlay.KiemVu.Entities { public class Enum {\n"
        + "\n".join(result) + "\n}}\n"
    )


def item_keys(folder):
    enum_types(folder, ("ItemPramenter", "MoneyType"))
    source = read("Client", "Assets/Scripts/FSPlay/GameEngine/Logic/Global.cs")
    lines = source.decode("utf-8-sig").splitlines()
    start = lines.index("        public static int GetBitValue(int whichOne)")
    stop = lines.index("        #endregion", start)
    fixture = Path("scripts/reference/ActivityContext.cs").read_text()
    (folder / "Context.cs").write_text(fixture.replace("// BIT_ACCESSORS", "\n".join(lines[start:stop])))
