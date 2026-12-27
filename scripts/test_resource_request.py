"""Check HTTP response handling with fake packs on a disposable loopback server."""

import argparse
from collections import Counter
import hashlib
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import os
from pathlib import Path
import subprocess
import tempfile
import threading
import time

ROOT = Path(__file__).resolve().parents[1]


def item(content, name=""):
    digest = hashlib.sha256(content).hexdigest()
    url = name or f"regions/{digest}.zip"
    return {"url": url, "size": len(content), "sha256": digest, "group": "required"}


def run(godot):
    hits = Counter()
    region = {"map": 3, "side": 128, "bounds": [100, 100, 5, 5],
              "grid": item(b"grid"), "images": item(b"images")}
    packs = {"world": item(b"world", "world.zip"), "actors": item(b"actors", "actors.zip")}
    catalog = {"schema": 1, "version": "test", "min_app": 1, "max_app": 1, "packs": packs}

    class Handler(BaseHTTPRequestHandler):
        def do_GET(self):
            key = self.path[1:]
            hits[key] += 1
            code = 200
            if key == "catalog.json":
                data = json.dumps(catalog).encode()
            elif key == "regions/3.json":
                data = json.dumps(region).encode()
            elif key == "regions/4.json":
                data = json.dumps(dict(region, map=4, grid=item(b"actors"))).encode()
            elif key == "actors.zip":
                code = 500 if hits[key] == 1 else 200
                data = b"actors"
            elif key == "slow":
                # Silent for longer than the one-second test budget.
                time.sleep(3)
                data = b"late"
            elif key == "success":
                data = b"fixture-body"
            elif key == "missing":
                code, data = 404, b"missing"
            elif key == "truncated":
                data = b"short"
            elif key in ("binary", "short"):
                data = bytes([0, 1, 255, 195, 169, 10])
            elif key == "fragments":
                data = b"z" * 65536 + bytes([0, 255, 3])
            elif key == "chunks":
                data = b"a" * 65536 + b"b" * 65536
            elif key in ("204", "200", "500", "404"):
                code = int(key)
                data = b"" if code == 204 else b"download"
            else:
                # Deliberately larger than the declared pack, like an HTML error.
                code = 404
                data = b"missing pack"
            self.send_response(code)
            self.send_header("Content-Length", str(100 if key in ("short", "truncated") else len(data)))
            self.end_headers()
            if key in ("chunks", "fragments"):
                self.wfile.write(data[:65536])
                self.wfile.flush()
                time.sleep(0.4)
                data = data[65536:]
            self.wfile.write(data)

        def log_message(self, *_):
            pass

    with tempfile.TemporaryDirectory() as tmp, ThreadingHTTPServer(("127.0.0.1", 0), Handler) as server:
        origin = f"http://127.0.0.1:{server.server_port}/"
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            result = subprocess.run(
                [godot, "--headless", "--path", str(ROOT / "client"),
                 "--script", str(Path(__file__).with_suffix(".gd").resolve()), "--", origin, tmp],
                env=dict(os.environ, HOME=tmp, XDG_DATA_HOME=tmp), timeout=25, text=True,
                stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
            )
        except subprocess.TimeoutExpired as error:
            print((error.stdout or b"").decode(errors="replace")[-1400:], flush=True)
            raise
        finally:
            server.shutdown()
            thread.join()
    print(result.stdout, end="")
    assert result.returncode == 0 and "ERROR" not in result.stdout and "PASS transfer" in result.stdout
    assert hits == {"success": 1, "missing": 1, "truncated": 1,
                    "binary": 4, "fragments": 1, "short": 3, "chunks": 1, "204": 1, "200": 3, "slow": 1, "404": 2, "500": 1, "catalog.json": 2,
                    "actors.zip": 2, "world.zip": 1, "regions/ui.json": 1, "regions/3.json": 1, "regions/4.json": 1,
                    region["grid"]["url"]: 1, region["images"]["url"]: 1}, hits
    print("PASS transfer request counts")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default=os.getenv("GODOT", "godot"))
    run(parser.parse_args().godot)
