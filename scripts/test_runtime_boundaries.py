"""Compare cached byte loading and frame yields with the pinned resource loader, offline."""

import os
from pathlib import Path
import subprocess
import tempfile
from inputs import read

HERE = Path(__file__).resolve().parent
SOURCE = "Assets/Scripts/FSPlay/KiemVu/"


def run():
    with tempfile.TemporaryDirectory() as folder:
        root = Path(folder).resolve()
        (root / "NuGet.Config").write_text("<configuration><packageSources><clear/></packageSources></configuration>")
        (root / "Probe.csproj").write_text("""<Project Sdk="Microsoft.NET.Sdk"><PropertyGroup>
            <OutputType>Exe</OutputType><TargetFramework>net8.0</TargetFramework>
            </PropertyGroup></Project>""")
        for path in ("Utilities/KTCrypto.cs", "Loader/Manager/ClientRuntimeBoundaries.cs"):
            (root / Path(path).name).write_bytes(read("Client",SOURCE+path))
        loader = read("Client",SOURCE+"Loader/Manager/ResourceLoader.cs").decode("utf-8-sig")
        start = loader.index("public static IResourceFileStore BrowserFiles")
        end = loader.index("\n        }",loader.index("private static IEnumerator LoadCachedBundleForBrowser"))+10
        (root / "Loader.cs").write_text(
            "using System;using System.IO;using System.Collections;using UnityEngine;"
            "using FSPlay.KiemVu.Loader;using FSPlay.KiemVu.Utilities;\n"
            "partial class Reference {\n"+loader[start:end]+"\n}\n")
        (root / "Probe.cs").write_bytes((HERE / "reference/RuntimeBoundaries.cs").read_bytes())
        env = dict(os.environ, DOTNET_CLI_TELEMETRY_OPTOUT="1", DOTNET_NOLOGO="1", XDG_DATA_HOME=str(root))
        subprocess.run(["dotnet","build","-v:q"],env=env,cwd=root,timeout=60,check=True)
        output = subprocess.check_output(["dotnet","bin/Debug/net8.0/Probe.dll"],env=env,cwd=root,timeout=15)
        (root / "samples.txt").write_bytes(output)
        result = subprocess.run([os.getenv("G","godot"),"--headless","--path",HERE.parent / "client",
                                 "--script",HERE / "test_runtime_boundaries.gd","--quit-after","150","--",root],
                                env=env,capture_output=True,text=True,timeout=30,check=True)
        assert "PASS runtime" in result.stdout and "ERROR" not in result.stderr, result
        print(result.stdout.strip())


if __name__=="__main__":
    run()
