"""Run a synthetic login-form compatibility check, without using any account files."""

import argparse
import os
from pathlib import Path
import subprocess
import tempfile

from inputs import read


def run(godot):
    here = Path(__file__).resolve().parent
    with tempfile.TemporaryDirectory() as temp:
        folder = Path(temp)
        base = "Assets/Scripts/FSPlay/KiemVu/"
        crypto = read("Client", base + "Utilities/KTCrypto.cs").decode("utf-8-sig")
        reader = read("Client", base + "Loader/Base/LoadSavedAccountInfo.cs").decode("utf-8-sig")
        (folder / "Reference.csproj").write_text(
            '<Project Sdk="Microsoft.NET.Sdk"><PropertyGroup><TargetFramework>net8.0</TargetFramework>'
            '<OutputType>Exe</OutputType><ImplicitUsings>enable</ImplicitUsings></PropertyGroup></Project>'
        )
        (folder / "Model.cs").write_text(
            "using System.Text; using System.Security.Cryptography;\n"
            + crypto[crypto.index("public static class KTResourceCrypto"):].rsplit("}", 1)[0]
        )
        (folder / "Reader.cs").write_text(
            "using System.Collections; using System.Text; using System.Xml.Linq; using File = FileSlot;\n"
            + reader[reader.index("public class LoadSavedAccountInfo"):].rsplit("}", 1)[0]
        )
        (folder / "Probe.cs").write_bytes((here / "reference/SavedAccount.cs").read_bytes())
        subprocess.run(
            ["dotnet", "build", "--nologo", "-c", "Release", "-v:q"], cwd=folder,
            check=True, timeout=60,
        )
        # Send only the generated test cases through an anonymous pipe.
        rows = subprocess.check_output(
            ["dotnet", "bin/Release/net8.0/Reference.dll"], cwd=folder, timeout=10,
        )
        result = subprocess.run(
            [godot, "--headless", "--quit-after", "3", "--path", str(here.parent / "client"),
             "--script", str(here / "test_saved_account.gd")],
            env=dict(os.environ, HOME=temp, XDG_DATA_HOME=temp),
            input=rows, cwd=folder, capture_output=True, timeout=15,
        )
        if result.returncode or b"ERROR" in result.stderr or b"PASS account prefill" not in result.stdout:
            raise RuntimeError(result.stderr.decode()[:500])
        print("PASS account prefill, pinned C# reader and Godot form, 11 in-memory examples")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default=os.getenv("GODOT", "godot"))
    run(parser.parse_args().godot)
