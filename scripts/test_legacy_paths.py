"""Compare URL formatting and file/directory resolution without making network requests."""
import json
import os
from pathlib import Path
import subprocess
import tempfile

from inputs import read

HERE = Path(__file__).resolve().parent


def run():
    with tempfile.TemporaryDirectory() as tmp:
        base = Path(tmp)
        (base / "PathUtils.cs").write_bytes(read("Client", "Assets/Scripts/FSPlay/GameEngine/Logic/PathUtils.cs"))
        (base / "Program.cs").write_bytes((HERE / "reference/LegacyPaths.cs").read_bytes())
        (base / "NuGet.Config").write_text("<configuration><packageSources><clear/></packageSources></configuration>")
        (base / "Paths.csproj").write_text("""<Project Sdk="Microsoft.NET.Sdk"><PropertyGroup>
          <TargetFramework>net8.0</TargetFramework><OutputType>Exe</OutputType></PropertyGroup></Project>""")
        rows = []
        for symbol in ["NATIVE", "UNITY_WEBGL"]:
            output = subprocess.check_output(
                ["dotnet", "run", "-p:DefineConstants=" + symbol], cwd=base, timeout=60, text=True)
            rows.extend(json.loads(line) for line in output.splitlines() if line.startswith('["'))
        assert len(rows) == 66
        fixture = base / "paths.json"
        fixture.write_text(json.dumps(rows))
        result = subprocess.run([os.environ.get("G", "godot"), "--headless", "--path", HERE.parent / "client",
                                 "--quit-after", "20", "-s", HERE / "test_legacy_paths.gd", "--", fixture],
                                text=True, capture_output=True, timeout=25)
        assert result.returncode == 0 and "PASS 66" in result.stdout and "ERROR:" not in result.stderr, result.stderr
        print("PASS 66 path cases across six target profiles")


if __name__ == "__main__":
    run()
