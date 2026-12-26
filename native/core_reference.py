#!/usr/bin/env python3
"""Use the normal C# oracle generation, running native probes in place of scripts/reference/network.gd."""
import os
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[1]


def launch():
    args = sys.argv[1:]
    index = args.index("--script") + 1
    option = args[args.index("--") + 1]
    feature = {"--direct": "protobuf", "--contracts": "protobuf", "--activities": "activity"}[option]
    if Path(args[index]).name != "network.gd":
        raise SystemExit("Unexpected reference entry point")
    args[index] = str(ROOT / f"scripts/test_core_{feature}.gd")
    engine = os.environ.pop("CORE_GODOT")
    os.environ["G"] = engine
    os.execvp(engine, [engine, *args])


def compare_all():
    sys.path.insert(0, str(ROOT / "scripts"))
    from compare_reference import compare
    os.environ["CORE_GODOT"] = os.environ["G"]
    os.environ["G"] = str(Path(__file__).resolve())
    compare("direct", "direct", 893, [
        "Server/Data/ProtoUtil.cs",
        "FSPlay/KiemVu/Network/Data/Role/CSPropAddPoint.cs",
        "FSPlay/KiemVu/Network/Data/Item/SCModGoods.cs",
        "FSPlay/KiemVu/Network/Data/Item/SC_SprUseGoods.cs",
    ], ["ClientTools", "zlib.net"])
    models = (ROOT / "scripts/reference/contracts.txt").read_text().splitlines()
    compare("activities", "activities", 160, models, ["ClientTools", "zlib.net"])
    compare("contracts", "contracts", 700, models, ["ClientTools", "zlib.net"])


if __name__ == "__main__":
    if len(sys.argv) > 1:
        launch()
    else:
        compare_all()
