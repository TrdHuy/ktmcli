"""Verify inbound packet admission against the pinned desktop dispatcher, without a server."""

import json
import os
from pathlib import Path
import subprocess
import tempfile

from test_client_baseline import SUPPORT, prepare

ROOT = Path(__file__).resolve().parents[1]
PROBE = r"""
using System;
using System.Collections.Generic;
using System.Text;
using System.Text.Json;
using FSPlay.GameEngine.Network;
using NUnit.Framework;

public class DispatchProbe {
    [Test] public void Observe() {
        var client = new TCPClient();
        using var socket = client.CurrentSocket;
        var seen = new List<object>();
        client.SocketConnect += (_, e) => seen.Add(new { id=e.CmdID, fields=e.fields, body=e.bytesData });
        try {
            var payload = Encoding.UTF8.GetBytes("\uFEFFThử::🌱:ignored");
            for (int id = 0; id <= ushort.MaxValue; ++id)
                if (!TCPCmdHandler.ProcessServerCmd(client, id, payload, payload.Length - 7))
                    Assert.Fail("Unexpected disconnect on " + id);
            Array.Clear(payload);
            System.IO.File.WriteAllText(Environment.GetEnvironmentVariable("OUT_IDS"), JsonSerializer.Serialize(seen));
        } finally { client.Destroy(); }
    }
}
"""


def run():
    with tempfile.TemporaryDirectory() as folder:
        env = {k: os.environ[k] for k in ("PATH", "HOME", "LANG", "DOTNET_ROOT", "NUGET_PACKAGES") if k in os.environ}
        ids = Path(folder) / "accepted.txt"
        env.update(OUT_IDS=str(ids), DOTNET_CLI_TELEMETRY_OPTOUT="1", DOTNET_CLI_WORKLOAD_UPDATE_NOTIFY_DISABLE="1")
        project = prepare(Path(folder), "ClientBaseline", SUPPORT)
        project.with_name("DispatchProbe.cs").write_text(PROBE)
        subprocess.run(["dotnet", "test", project, "-c", "Release", "--nologo", "-v:q"],
                       env=env, cwd=folder, timeout=90, check=True)
        events = json.loads(ids.read_text())
        commands = [row["id"] for row in events]
        binary = sum(row["fields"] is None for row in events)
        print(f"Reference split: {len(events)-binary} text, {binary} binary")
        assert commands == sorted(set(commands))
        editor = os.environ.get("G", os.environ.get("GODOT", "godot"))
        result = subprocess.run(
            [editor, "--headless", "--path", ROOT / "client", "--quit-after", "1000",
             "--script", ROOT / "scripts/test_connection.gd", "--", "--dispatch-table", ids],
            env=dict(HOME=folder, PATH=os.environ["PATH"]), capture_output=True, timeout=30)
        if result.returncode or b"ERROR:" in result.stderr or b"PASS all 65536" not in result.stdout:
            raise RuntimeError(result.stderr.decode(errors="replace")[:512])
        print(f"PASS 65536 inbound IDs, {len(commands)} desktop callbacks and two server extensions")


if __name__ == "__main__":
    run()
