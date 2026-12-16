"""Run the linked protocol baseline and its original test doubles without any SDK or game endpoint."""

import os
from pathlib import Path
import subprocess
import tempfile
import xml.etree.ElementTree as ET

from inputs import read

CASES = ("ConnectionTests", "FramingTests", "PacketTests", "DtoTests", "DispatchTests",
         "BundleRequestLifetimeTests", "WebGLMonsterBundleNamesTests", "WindowsCryptoTests")
SUPPORT = ("DiagnosticSink", "DisplayOnlyStub", "WireHex")


def prepare(root, suite, cases):
    folder = root / "tests" / suite
    folder.mkdir(parents=True)
    project = folder / (suite + ".csproj")

    def stage(target):
        target = target.resolve()
        data = read("Client", target.relative_to(root).as_posix())
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(data)

    stage(project)
    project.write_bytes(project.read_bytes().replace(b"net10.0", b"net8.0"))
    config = ET.parse(project)
    for row in config.findall(".//Compile"):
        stage(folder / row.attrib["Include"])
    for row in config.findall(".//HintPath"):
        stage(folder / row.text)
    for case in cases:
        stage(folder / (case + ".cs"))
    if suite == "ClientBaseline":
        stage(folder / "windows-sortbytes.txt")
        stage(folder / "windows-crypto.txt")
    (root / "NuGet.Config").write_text("<configuration><packageSources><clear/></packageSources></configuration>")
    return project


def run():
    env = {k: os.environ[k] for k in ("PATH", "HOME", "LANG", "DOTNET_ROOT", "NUGET_PACKAGES") if k in os.environ}
    env.update(DOTNET_CLI_TELEMETRY_OPTOUT="1", DOTNET_CLI_WORKLOAD_UPDATE_NOTIFY_DISABLE="1", DOTNET_NOLOGO="1")
    with tempfile.TemporaryDirectory() as folder:
        root = Path(folder).resolve()
        for suite, cases, expected in [("ClientBaseline", CASES + SUPPORT, CASES),
                                       ("WebGLTransport", ("SessionTests",), ("SessionTests",))]:
            project = prepare(root, suite, cases)
            report_path = root / (suite + ".trx")
            subprocess.run(["dotnet", "test", project, "-c", "Release", "--nologo", "-v:q",
                            "--logger", f"trx;LogFileName={report_path.name}", "--results-directory", root],
                           env=env, cwd=root, timeout=90, check=True, capture_output=True)
            report = ET.parse(report_path)
            methods = {row.attrib["className"].split(".")[-1] for row in report.findall(".//{*}TestMethod")}
            assert methods == set(expected), methods
            results = report.findall(".//{*}UnitTestResult")
            assert results and all(row.attrib["outcome"] == "Passed" for row in results)
            print(f"PASS {suite}: {len(results)} reference cases")
            if suite == "ClientBaseline":
                (root / "packets.txt").write_bytes((project.parent / "windows-sortbytes.txt").read_bytes())
        scripts = Path(__file__).resolve().parent
        godot = os.environ.get("G", os.environ.get("GODOT", "godot"))
        env["XDG_DATA_HOME"] = str(root / "data")
        for name, marker in [("client_baseline", "PASS baseline"), ("connection", "PASS connection")]:
            result = subprocess.run([godot, "--headless", "--path", scripts.parent / "client",
                                     "--quit-after", "480", "--script", scripts / f"test_{name}.gd", "--", root],
                                    env=env, timeout=35, capture_output=True, text=True, check=True)
            assert marker in result.stdout and "ERROR" not in result.stderr, result
            print(result.stdout.strip())


if __name__ == "__main__":
    run()
