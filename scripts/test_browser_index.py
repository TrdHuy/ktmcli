"""Check pinned WebGL index and JS timing tests against Godot pack and loopback checks."""

import json
import os
from pathlib import Path
import subprocess
import tempfile

from inputs import read
from test_resource_request import run as check_transfer

HERE = Path(__file__).resolve().parent


def check(root, godot):
    script = "tests/WebGLTransport/resource-performance.test.cjs"
    for source in (script, "Assets/Plugins/WebGL/KiemTheResources.jslib"):
        target = root / source
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(read("Client", source))
    subprocess.run(["node", "--test", script], cwd=root, check=True, timeout=25)
    # Compile only the index and its public queries. No native imports or engine stubs for loading.
    source = read("Client", "Assets/Scripts/FSPlay/KiemVu/Loader/Manager/BrowserBundleLoader.cs")
    index, marker, _ = source.partition(b"private sealed class RoutineHost")
    assert marker
    (root / "Index.cs").write_bytes(index + b"}}")
    (root / "Test.cs").write_bytes((HERE / "reference/BrowserIndex.cs").read_bytes())
    (root / "Test.csproj").write_text("""<Project Sdk="Microsoft.NET.Sdk"><PropertyGroup>
        <TargetFramework>net8.0</TargetFramework><OutputType>Exe</OutputType>
        <NoWarn>CS0649</NoWarn></PropertyGroup></Project>""")
    (root / "NuGet.Config").write_text("<configuration><packageSources><clear/></packageSources></configuration>")
    env = dict(os.environ, DOTNET_CLI_TELEMETRY_OPTOUT="1", DOTNET_NOLOGO="1")
    subprocess.run(["dotnet", "build", "-v:q"], cwd=root, env=env, check=True, timeout=60)
    lines = subprocess.check_output(["dotnet", "bin/Debug/net8.0/Test.dll"], cwd=root, env=env, timeout=10)
    fixture = root / "result.json"
    fixture.write_text(json.dumps([json.loads(line) for line in lines.splitlines()]))
    result = subprocess.run([godot, "--headless", "--path", HERE.parent / "client", "--quit-after", "20",
                             "--script", HERE / "test_browser_index.gd", "--", fixture],
                            text=True, capture_output=True, timeout=20, check=True)
    assert "PASS browser index" in result.stdout and "ERROR" not in result.stderr, result
    print(result.stdout.strip())


if __name__ == "__main__":
    binary = os.environ.get("GODOT", "godot")
    with tempfile.TemporaryDirectory() as tmp:
        check(Path(tmp), binary)
    check_transfer(binary)
