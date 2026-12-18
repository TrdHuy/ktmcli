"""Run the linked protocol baseline and its original test doubles without any SDK or game endpoint."""

import os
from pathlib import Path
import subprocess
import tempfile
import xml.etree.ElementTree as ET

from inputs import read
from test_windows_vectors import main as check_windows_vectors

CASES = ("BaselineTests", "ConnectionTests", "FramingTests", "PacketTests", "DtoTests", "DispatchTests",
         "BundleRequestLifetimeTests", "WebGLMonsterBundleNamesTests", "WindowsCryptoTests")
SUPPORT = ("DiagnosticSink", "DisplayOnlyStub", "WireHex")
EDITOR = ("ClientBaselineTests", "WindowsCryptoTests", "ResourceSliceTests")

SUPPORT_CHECKS = r"""
using System;
using System.IO;
using NUnit.Framework;

[NonParallelizable]
public class BoundaryTests {
    sealed class Unprintable : Exception {
        public override string ToString() => throw new InvalidOperationException();
    }

    [Test]
    public void DiagnosticsDoNotReadOrPrintTheirArgument() {
        var output = Console.Out;
        var errors = Console.Error;
        using var sink = new StringWriter();
        try {
            Console.SetOut(sink);
            Console.SetError(sink);
            var sample = new Unprintable();
            KTDebug.Log(sample);
            KTDebug.LogError(sample);
            KTDebug.LogException(sample);
        } finally {
            Console.SetOut(output);
            Console.SetError(errors);
        }
        Assert.That(sink.ToString(), Is.Empty);
    }

    [Test]
    public void ProtocolFixturesRejectDisplayFormatting() {
        Assert.Throws<NotSupportedException>(() => FSPlay.KiemVu.KTGlobal.BytesToString(1024L));
    }
}
"""


def prepare(root, suite, cases):
    folder = root / "tests" / suite
    folder.mkdir(parents=True)
    project = folder / (suite + ".csproj")

    def stage(target):
        target = target.resolve()
        data = read("Client", target.relative_to(root).as_posix())
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(data)

    if suite == "EditorCrypto":
        # Preserve the original reflection targets. Use the baseline display stub and a temporary Application.dataPath.
        xml = ET.fromstring(read("Client", "tests/ClientBaseline/ClientBaseline.csproj"))
        probe = ET.fromstring('<Project Sdk="Microsoft.NET.Sdk"><PropertyGroup>'
                              '<TargetFramework>net8.0</TargetFramework><AssemblyName>Assembly-CSharp</AssemblyName>'
                              '</PropertyGroup><ItemGroup/></Project>')
        items = probe.find("ItemGroup")
        items.extend(xml.findall(".//PackageReference"))
        stage(root / "tests/ClientBaseline/DisplayOnlyStub.cs")
        ET.SubElement(items, "Compile", Include="../ClientBaseline/DisplayOnlyStub.cs")
        for name in ("Utilities/KTCrypto.cs", "Entities/System/UpdateFiles.cs"):
            source = "Assets/Scripts/FSPlay/KiemVu/" + name
            stage(root / source)
            ET.SubElement(items, "Compile", Include="../../" + source)
        for case in cases:
            source = "Assets/Tests/Editor/" + case + ".cs"
            stage(root / source)
            ET.SubElement(items, "Compile", Include="../../" + source)
        stage(root / "tests/ClientBaseline/windows-crypto.txt")
        ET.SubElement(items, "None", Include="../ClientBaseline/windows-crypto.txt",
                      Link="tests/ClientBaseline/windows-crypto.txt", CopyToOutputDirectory="PreserveNewest")
        (folder / "Application.cs").write_text(
            'namespace UnityEngine { public static class Application {'
            ' public static string dataPath => System.IO.Path.Combine(System.AppContext.BaseDirectory, "Assets");'
            ' } }')
        ET.ElementTree(probe).write(project)
        return project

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
                                       ("EditorCrypto", EDITOR, EDITOR),
                                       ("WebGLTransport", ("SessionTests",), ("SessionTests",))]:
            project = prepare(root, suite, cases)
            if suite == "ClientBaseline":
                (project.parent / "BoundaryTests.cs").write_text(SUPPORT_CHECKS)
                expected += ("BoundaryTests",)
            report_path = root / (suite + ".trx")
            subprocess.run(["dotnet", "test", project, "-c", "Release", "--nologo", "-v:q",
                            "--logger", f"trx;LogFileName={report_path.name}", "--results-directory", root],
                           env=env, cwd=root, timeout=90, check=True, capture_output=True)
            report = ET.parse(report_path)
            methods = {row.attrib["className"].split(".")[-1] for row in report.findall(".//{*}TestMethod")}
            assert methods == set(expected), methods
            results = report.findall(".//{*}UnitTestResult")
            assert results and all(row.attrib["outcome"] == "Passed" for row in results)
            if "WindowsCryptoTests" in expected:
                prefix = ("Editor" if suite == "EditorCrypto" else "") + "WindowsCrypto_"
                captures = {row.attrib["testName"] for row in results if row.attrib["testName"].startswith(prefix)}
                kinds = ["credential"] * 4 + ["resource"] * 6
                assert captures == {prefix + kind + "_" + str(i) for i, kind in enumerate(kinds, 1)}
            if suite == "EditorCrypto":
                assert len(results) == 18
            if suite == "ClientBaseline":
                extra = {"DiagnosticsDoNotReadOrPrintTheirArgument", "ProtocolFixturesRejectDisplayFormatting"}
                assert extra <= {row.attrib["testName"] for row in results}
                print("PASS two isolated baseline test doubles")
                results = [row for row in results if row.attrib["testName"] not in extra]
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
    check_windows_vectors()


if __name__ == "__main__":
    run()
