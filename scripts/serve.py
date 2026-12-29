"""Local QA only. Control the response using a file outside the served paths."""

import json
import os
import re
import sys
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from socketserver import TCPServer

root = Path(sys.argv[1] if len(sys.argv) > 1 else "out/http")
# content_sync.py keeps immutable packs outside each release, so clients on the previous index still work.
packs = os.getenv("PACKS")


class LocalOrigin(ThreadingHTTPServer):
    def server_bind(self):
        # HTTPServer normally reverse-resolves its own address before listen().
        # This fixture always binds numeric loopback and requires no DNS.
        TCPServer.server_bind(self)
        self.server_name, self.server_port = self.server_address


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        if re.fullmatch(r"/catalog\.json\?retry=[a-f0-9]{32}", self.path):
            self.path = "/catalog.json"
        if re.fullmatch(
            r"/regions/(?:(?:offline|voices|music|atlas|spell-audio|cast-audio|ui)\.json|(?:spells|auras)(?:\.[a-z0-9]+)?\.json|base\.[a-z0-9]+\.json|layers(?:-[A-Za-z0-9]+(?:\.[a-z0-9]+)?)?\.json|previews\.json|units(?:-(?:normalrun|fightstand|attack1|attack2|wound|die))?(?:\.[a-z0-9]+)?\.json|[0-9]{1,6}\.json|[a-f0-9]{64}\.zip)", self.path
        ):
            target = root.parent / self.path[1:]
            if packs and target.suffix == ".zip":
                target = Path(packs) / target.name
            if not target.is_file():
                self.send_error(404)
                return
            body = target.read_bytes()
            self.send_response(200)
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)
            print("region", self.path, len(body), flush=True)
            return
        if self.path == "/session.json":
            filename = os.getenv("SESSION_CONFIG")
            if not filename:
                self.send_error(404)
                return
            config = json.loads(Path(filename).read_text())
            body = json.dumps(
                {
                    k: config[k]
                    for k in ("sdk_port", "game_port", "sdk_url", "game_host", "direct_servers", "recharge_url", "login_marker", "verify_marker", "forwards", "cross_forwards", "trace_visual", "push_voice_url", "get_voice_url")
                    if k in config
                }
            ).encode()
            self.send_response(200)
            self.send_header("Cache-Control", "no-store")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)
            return
        mode = (root / "mode").read_text().strip()
        version = mode if mode in ("v1", "v2", "v3") else "v3"
        if self.path not in (
            "/catalog.json",
            "/world.zip",
            "/loading.png",
            "/intro.zip",
            "/actors.zip",
            "/outfit.zip",
        ):
            self.send_error(404)
            return
        body = (root / version / self.path[1:]).read_bytes()
        if mode == "incompatible" and self.path == "/catalog.json":
            body = body.replace(b'"schema": 1', b'"schema": 9')
        self.send_response(200)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        if self.path == "/actors.zip":
            if mode == "bad":
                body = bytes([body[0] ^ 1]) + body[1:]
            elif mode == "cut":
                body = body[: len(body) // 2]
        print(mode, self.path, len(body), flush=True)
        self.wfile.write(body)

    def log_message(self, *args):
        pass


with LocalOrigin(("127.0.0.1", 41980), Handler) as server:
    print("LISTENING", flush=True)
    server.serve_forever()
