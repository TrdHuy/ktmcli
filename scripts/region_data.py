"""Resolve first-install map configuration, using the pinned client's reader locally."""

import subprocess
import tempfile
import xml.etree.ElementTree as ET
from pathlib import Path

from inputs import read


def installed(files, manifest):
    result = {}
    for row in manifest.iter("Zip"):
        name = row.get("Name", "").lower()
        if (
            not name.startswith("data/resources/map/mapconfig_")
            or row.get("IsFistDownload") != "true"
        ):
            continue
        prefix = "map/" + Path(name).stem + "/data/mapconfig/"
        for path, oid in files.items():
            if path.startswith(prefix) and path.endswith(".unity3d"):
                result[Path(path).stem] = oid
    return result


def decode(bundles):
    # Build the private reader only in a disposable directory. The exported
    # packs contain no executable, initialization data or Unity source files.
    import UnityPy

    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        (root / "Reader.csproj").write_text(
            '<Project Sdk="Microsoft.NET.Sdk"><PropertyGroup><OutputType>Exe</OutputType>'
            "<TargetFramework>net8.0</TargetFramework></PropertyGroup></Project>"
        )
        (root / "NuGet.Config").write_text(
            "<configuration><packageSources><clear/></packageSources></configuration>"
        )
        code = read(
            "Client", "Assets/Scripts/FSPlay/KiemVu/Utilities/KTCrypto.cs"
        ).decode("utf-8-sig")
        (root / "Reader.cs").write_text(
            "using System;using System.IO;using System.Text;using System.Linq;"
            "using System.Collections.Generic;using System.Security.Cryptography;\n"
            + code[code.index("public static class KTResourceCrypto") :].rstrip()[:-1]
        )
        init = read("Client", "Assets/Scripts/FSPlay/MainGame.cs").decode().splitlines()
        (root / "Program.cs").write_text(
            "using System.IO;\n"
            + next(line for line in init if "KTResourceCrypto.SetKey(" in line)
            + '\nforeach(var file in Directory.GetFiles(".","*.bin"))'
            " File.WriteAllBytes(file,KTResourceCrypto.Decrypt(File.ReadAllBytes(file)));"
        )
        for digest, data in bundles.items():
            (root / (digest + ".bin")).write_bytes(data)
        subprocess.run(
            ["dotnet", "run", "-c", "Release"],
            cwd=root,
            check=True,
            capture_output=True,
        )
        for digest in bundles:
            env = UnityPy.load((root / (digest + ".bin")).read_bytes())
            yield (
                digest,
                {
                    Path(path).name.lower(): entry.read().m_Script.encode(
                        "utf-8", "surrogateescape"
                    )
                    for path, entry in env.container.items()
                    if Path(path).name.lower()
                    in (
                        "obs.txt",
                        "blur.txt",
                        "obs.xml",
                        "npcs.xml",
                        "teleports.xml",
                        "monsters.xml",
                        "zones.xml",
                        "growpoints.xml",
                        "mapsetting.xml",
                    )
                },
            )


def actor_names():
    names = {}
    for source, selector in [("monster", "Monster"), ("npc", "NPCs/NPC")]:
        root = ET.fromstring(read("Client", f"Assets/config/{source}.xml"))
        for node in root.findall(selector):
            names[int(node.attrib["ID"])] = node.attrib["Name"]
    return names


def markers(config, names):
    result = {"npc": [], "monster": [], "gather": [], "portal": []}
    for key, filename, tag in [
        ("npc", "npcs", "NPC"),
        ("monster", "monsters", "Monster"),
        ("gather", "growpoints", "GrowPoint"),
        ("portal", "teleports", "Teleport"),
    ]:
        if key == "gather" and filename + ".xml" not in config:
            continue
        root = ET.fromstring(config[filename + ".xml"])
        for node in root.findall(tag + "s/" + tag):
            attrs = node.attrib
            if key == "npc" and int(attrs.get("VisibleOnMinimap", 0)) != 1:
                continue
            code = int(attrs["Code"])
            name = names.get(code, "")
            if key == "npc" and "Name" in attrs:
                name = attrs.get("MinimapName") or attrs["Name"]
            elif key == "gather":
                name = attrs["Name"] or name
            elif key == "portal":
                name = attrs["Tip"]
            prefix = "Pos" if key == "gather" else ""
            item = [code, name, int(attrs[prefix + "X"]), int(attrs[prefix + "Y"])]
            if key == "portal":
                item.extend(int(attrs[field]) for field in ("To", "Key", "ToX", "ToY", "Radius"))
            result[key].append(item)
    if "zones.xml" in config:
        zones = ET.fromstring(config["zones.xml"])
        locations = [
            [0, node.attrib["Name"], int(node.attrib["X"]), int(node.attrib["Y"])]
            for node in zones.findall("Zones/Zone")
        ]
        if locations:
            result["zone"] = locations
    return result
