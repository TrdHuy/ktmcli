"""Compile the two unmodified upstream structs outside the repository and compare results."""

import os
import shutil
import subprocess
import tempfile
from pathlib import Path

from inputs import CLIENT, read


def main():
    with tempfile.TemporaryDirectory() as tmp:
        folder = Path(tmp)
        (folder / "Reference.csproj").write_text(
            '<Project Sdk="Microsoft.NET.Sdk"><PropertyGroup><OutputType>Exe</OutputType>'
            "<TargetFramework>net8.0</TargetFramework></PropertyGroup></Project>"
        )
        (folder / "NuGet.Config").write_text(
            "<configuration><packageSources><clear/></packageSources></configuration>"
        )
        for name in ("Point.cs", "PointF.cs"):
            (folder / name).write_bytes(
                read("Client", "Assets/Scripts/FSPlay/Drawing/" + name)
            )
        shutil.copy("scripts/reference/Points.cs", folder)
        subprocess.run(
            ["dotnet", "build", "--nologo", "-c", "Release"], cwd=folder, check=True
        )
        path = folder / "points.jsonl"
        with path.open("wb") as output:
            subprocess.run(
                ["dotnet", "bin/Release/net8.0/Reference.dll"],
                cwd=folder,
                stdout=output,
                check=True,
            )
        count = len(path.read_bytes().splitlines())
        print("Reference", CLIENT, count, "cases", flush=True)
        result = subprocess.run(
            [
                os.environ["G"],
                "--headless",
                "--path",
                "client",
                "--script",
                "check.gd",
                "--",
                "--points",
                str(path),
            ],
            capture_output=True,
            text=True,
            timeout=30,
        )
        print(result.stdout + result.stderr, end="")
        if (
            count != 361
            or result.returncode
            or result.stderr
            or f"PASS coordinates {count}" not in result.stdout.splitlines()
        ):
            raise SystemExit("Coordinate comparison failed")


if __name__ == "__main__":
    main()
