"""Compare the pinned .NET journey with Godot using two disposable loopback services."""
from contextlib import contextmanager
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import os
from pathlib import Path
from socketserver import StreamRequestHandler, ThreadingTCPServer
import struct
import subprocess
import tempfile
import threading
import xml.etree.ElementTree as ET
import zlib

from inputs import read


def build(root, env, probe=None):
    folder = root / "tools/headless-client"
    folder.mkdir(parents=True)
    (root / "NuGet.Config").write_text("<configuration><packageSources><clear/></packageSources></configuration>")
    if probe is not None:
        (folder / "Program.cs").write_bytes(probe.read_bytes())
    else:
        for name in ["Journey", "Wire", "Program", "RoleSnapshot"]:
            (folder / f"{name}.cs").write_bytes(read("Client", f"tools/headless-client/{name}.cs"))
    project = ET.fromstring(read("Client", "tools/headless-client/HeadlessClient.csproj"))
    project.find(".//TargetFramework").text = "net8.0"
    for entry in project.findall(".//Compile"):
        path = entry.attrib["Include"].removeprefix("$(ClientRoot)/")
        (root / path).parent.mkdir(exist_ok=True, parents=True)
        (root / path).write_bytes(read("Client", path))
    for entry in project.findall(".//Reference"):
        path = folder / entry.attrib["HintPath"]
        path.parent.mkdir(exist_ok=True)
        path.write_bytes(read("Client", f"Assets/Plugins/ImportantDLLs/{path.name}"))
    ET.ElementTree(project).write(folder / "HeadlessClient.csproj")
    subprocess.run(["dotnet", "build", "-c", "Release", "-v:q"], cwd=folder,
                   check=True, env=env, timeout=60)
    return ["dotnet", str(folder / "bin/Release/net8.0/Integration.dll")]


class SDK(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def do_POST(self):
        self.rfile.read(int(self.headers["Content-Length"]))
        self.server.calls.append(self.path)
        body = {
            "/RegisterSDK.aspx": b"\x08\x00\x12\x02OK",
            "/LoginSDK.aspx": b"\x08\x00\x12\x02OK\x1a\x03abc",
            "/VerifyAccount.aspx": b"\x0a\x017\x12\x0aqa01234567\x18\x01\x22\x011\x2a\x07fixture",
        }[self.path]
        self.send_response(200)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)


def reply(command, body):
    return struct.pack("<IH", len(body) + 2, command) + body


class Game(StreamRequestHandler):
    def handle(self):
        try:
            while header := self.rfile.read(4):
                size = int.from_bytes(header, "little") ^ 0x8C8C8C8C
                assert 7 <= size <= 131067
                packet = bytes(b ^ 0x8C for b in self.rfile.read(size))
                command = int.from_bytes(packet[:2], "little")
                assert packet[2] == (zlib.crc32(packet[3:]) % 255) ^ (command % 255)
                if getattr(self.server, "fixture_cli", False):
                    assert command in (20, 100, 101, 102, 104, 105, 106)
                if command in (20, 100, 101, 40000, 102, 104, 105, 106):
                    self.server.calls.append(command)
                    response = self.dispatch(command, packet[7:])
                    if getattr(self.server, "drift", False) and command == 104:
                        if self.server.calls.count(104) == 2:
                            response = response.replace(b"\x38\x2a", b"\x38\x2b")
                        self.wfile.write(response[:3])
                        response = response[3:]
                    self.wfile.write(response)
        except ConnectionResetError:
            return

    def dispatch(self, command, body):
        game = self.server
        if command == 20:
            assert body.endswith(b":7:qa01234567:1:1:fixture")
            return reply(command, b"7:qa01234567:abc:1")
        if command == 100:
            assert body.startswith(b"7:qa01234567:abc:")
            return reply(command, b"1:ok:0")
        if command == 40000:
            return reply(command, b"6")
        if command in (101, 102):
            if command == 102:
                nickname = b"P01234567$" if game.godot else b"P01234567"
                assert not game.level and body == b"7:qa01234567:0:0:" + nickname + b":1:6"
                game.level = 1
            else:
                assert body == b"7:1"
            roles = f"1:19$0$0$P01234567${game.level}$0$" if game.level else "0:"
            return reply(command, roles.encode())
        if command == 104:
            assert game.level and body.startswith(b"7:19:")
            # RoleSnapshot tags 1,2,5,7,12,13,14 (position 7800,3400).
            # Add fields 16..21 for the full UI fixture so the avatar is alive.
            vitals = getattr(game, "vitals", ())
            extra = b"".join(bytes((128 + index * 8, 1, value)) for index, value in enumerate(vitals))
            return reply(command, b"\x08\x13\x12\x09P01234567\x28" + bytes([game.level])
                         + b"\x38\x2a\x60\x06\x68\xf8\x3c\x70\xc8\x1a" + extra)
        if command == 105:
            assert body.startswith(b"19:") and body[3:].isdigit()
            return reply(command, b"19:0")
        assert command == 106 and body == b"19"
        result = reply(command, body)
        if game.level == 1:
            game.level = 10
            update = reply(141, b"19:10:0:100")
            result = update + result if getattr(game, "early", False) else result + update
        return result


@contextmanager
def services(godot, resume, http=SDK, drift=False, early=False):
    with ThreadingHTTPServer(("127.0.0.1", 0), http) as sdk, ThreadingTCPServer(("127.0.0.1", 0), Game) as game:
        game.early = early
        game.fixture_cli = not godot
        game.drift = drift
        game.level, game.godot = (10 if resume else 0), godot
        for service in (sdk, game):
            service.calls = []
            threading.Thread(target=service.serve_forever, args=(0.05,), daemon=True).start()
        try:
            yield str(sdk.server_port), str(game.server_address[1])
        finally:
            sdk.shutdown()
            game.shutdown()
        check_calls(sdk, game, godot, resume, drift)


def run(args, env, godot, resume, drift=False, early=False):
    with services(godot, resume, drift=drift, early=early) as (sdk_port, game_port):
        if godot:
            args += ["--", sdk_port, game_port, "resume" if resume else "fresh", env["HOME"]]
        else:
            env = dict(env, KTM_JOURNEY_USER="qa01234567", KTM_JOURNEY_SDK_PORT=sdk_port,
                       KTM_JOURNEY_GS_PORT=game_port, KTM_JOURNEY_EXPECT_LEVEL="10")
            if resume:
                args += ["--resume", env["KTM_JOURNEY_USER"]]
        result = subprocess.run(args, env=env, capture_output=True, timeout=35)
        mode = os.getenv("KTM_EXPECT_FRAMING")
        if mode and (godot or "--headless" in args):
            for direction in ("TX", "RX"):
                assert f"KTM_FRAME {mode} {direction}".encode() in result.stdout, direction
            assert b"KTM_FRAME mismatch" not in result.stdout + result.stderr
            assert b"KTM_FRAME missing" not in result.stdout + result.stderr
            if os.getenv("KTM_EXPECT_TCP"):
                assert result.stdout.count(b"KTM_TCP native TX RX") == 4
                if godot:
                    assert b"KTM_FRAME native dispatch" in result.stdout
        if drift:
            assert result.returncode != 0 and b"backend-journey=PASS" not in result.stdout
            return
        assert result.returncode == 0 and b"backend-journey=PASS" in result.stdout and b"ERROR:" not in result.stderr, (
            godot, resume, result.returncode)


def check_calls(sdk, game, godot, resume, drift=False):
    auth = ["/LoginSDK.aspx", "/VerifyAccount.aspx"]
    assert sdk.calls == ([] if resume else ["/RegisterSDK.aspx"]) + auth * (2 if godot else 1)
    start = [20, 100, 101]
    creation = [] if resume else ([40000, 102] if godot else [102])
    assert game.calls == start + creation + [104, 105, 106] + start + [104] + ([105] if godot else []) + ([] if drift else [106])


def main():
    with tempfile.TemporaryDirectory() as temp:
        env = dict(PATH=os.environ["PATH"], HOME=temp, NO_PROXY="*", DOTNET_NOLOGO="1",
                   DOTNET_CLI_TELEMETRY_OPTOUT="1", DOTNET_CLI_HOME=temp)
        oracle = build(Path(temp), env)
        engine = [os.environ.get("GODOT", "godot"), "--headless", "--path", "client", "--quit-after", "600",
                  "--script", str(Path(__file__).with_suffix(".gd").resolve())]
        cli = engine[:]
        cli[cli.index("--quit-after")+1] = "2400"
        cli[-1] = str(Path(__file__).with_name("fixture_cli.gd").resolve())
        cli.append("--")
        env["KTM_FIXTURE_PASSWORD"] = os.urandom(12).hex()
        for option, code in [(["--help"], 0), (["-h"], 0), (["--resume"], 2), (["invalid"], 2)]:
            for tool in (cli, oracle):
                assert subprocess.run(tool+option, env=env, capture_output=True, timeout=8).returncode == code
        for resume in (False, True):
            run(cli.copy(), env, False, resume)
            run(oracle.copy(), env, False, resume)
            run(engine.copy(), env, True, resume)
        for tool in (cli, oracle):
            run(tool.copy(), env, False, True, drift=True)
            run(tool.copy(), env, False, False, early=True)
        print("PASS .NET and Godot fresh/resume, TCP framing, level update and reconnect snapshots")


if __name__ == "__main__":
    main()
