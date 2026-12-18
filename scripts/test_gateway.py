"""Exercise the pinned gateway in a temp directory, without fetching packages."""

import os
from pathlib import Path
import re
import selectors
import subprocess
import tempfile

from inputs import read

HERE = Path(__file__).resolve().parent
FILES = [
    "tools/Gateway/Gateway.csproj", "tools/Gateway/GameGateway.cs", "tools/Gateway/GatewayAdmission.cs",
    "tests/Gateway/GatewayTests.csproj", "tests/Gateway/AdmissionTests.cs", "tests/Gateway/BridgeTests.cs",
    "tools/Gateway/Program.cs",
]


def prepare(root):
    (root / "NuGet.Config").write_text("<configuration><packageSources><clear/></packageSources></configuration>")
    for name in FILES:
        target = root / name
        target.parent.mkdir(parents=True, exist_ok=True)
        data = read("Client", name)
        # Use the existing offline .NET 8 test toolchain. Only the projects
        # change, not the gateway implementations or their NUnit tests.
        if name.endswith(".csproj"):
            data = data.replace(b"net10.0", b"net8.0")
        target.write_bytes(data)
    project = root / "Probe"
    project.mkdir()
    namespace = re.search(r"^namespace ([\w.]+);", (root / FILES[1]).read_text(), re.M)[1]
    (project / "Program.cs").write_text(f"using {namespace};\n" + (HERE / "reference/Loopback.cs").read_text())
    (project / "Probe.csproj").write_text(
        '<Project Sdk="Microsoft.NET.Sdk.Web"><PropertyGroup>'
        '<TargetFramework>net8.0</TargetFramework><ImplicitUsings>enable</ImplicitUsings>'
        '</PropertyGroup><ItemGroup><ProjectReference Include="../tools/Gateway/Gateway.csproj"/>'
        '</ItemGroup></Project>'
    )


def run(godot, browser=None):
    keys = ("PATH", "HOME", "LANG", "DOTNET_ROOT", "NUGET_PACKAGES")
    env = {key: os.environ[key] for key in keys if key in os.environ}
    env.update(DOTNET_CLI_TELEMETRY_OPTOUT="1", DOTNET_CLI_WORKLOAD_UPDATE_NOTIFY_DISABLE="1", DOTNET_NOLOGO="1")
    with tempfile.TemporaryDirectory() as temp:
        prepare(Path(temp))
        for op, project in [("test", FILES[3]), ("build", "Probe/Probe.csproj")]:
            subprocess.run(["dotnet", op, project, "-c", "Release", "--nologo", "-v:q"],
                           env=env, cwd=temp, timeout=90, check=True)
        with subprocess.Popen(["dotnet", "Probe/bin/Release/net8.0/Probe.dll"], cwd=temp,
                              env=env, stdout=subprocess.PIPE) as host:
            try:
                with selectors.DefaultSelector() as events:
                    events.register(host.stdout, selectors.EVENT_READ)
                    if not events.select(timeout=10):
                        raise TimeoutError("Gateway did not start")
                fixture = host.stdout.readline()
                if not fixture.startswith(b"{"):
                    raise RuntimeError("Missing loopback configuration")
                if browser:
                    browser(fixture)
                else:
                    result = subprocess.run(
                        [godot, "--headless", "--path", str(HERE.parent / "client"), "--script", str(HERE / "test_gateway_peer.gd")],
                        env=env, input=fixture, capture_output=True, timeout=12
                    )
                    if result.returncode or b"ERROR:" in result.stderr or b"PASS gateway" not in result.stdout:
                        raise RuntimeError("Loopback peer failed")
                if host.wait(timeout=5):
                    raise RuntimeError("Gateway did not finish cleanly")
            finally:
                if host.poll() is None:
                    host.kill()
        print("PASS compiled gateway entry point, DTO, framed 106, split 100/106 and 65539-byte loopback")


if __name__ == "__main__":
    run(os.environ.get("G", "godot"))
