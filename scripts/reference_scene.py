"""Compile only the pinned helpers needed by the original route scene."""
from inputs import read


def scene_helpers(folder):
    methods = []
    for name, signatures in {
        "Conversion": ["Vector2 WorldPositionToGridPosition", "Vector2 GridPositionToWorldPosition"],
        "Map": ["bool HasPath", "bool Bresenham", "List<ANode> GetLinearPath", "Point GetRandomNoObsPointAroundPos"],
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
