"""Exercise resource downloads through a loopback server with isolated Godot data."""

import argparse
import collections
import hashlib
import json
import os
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import shutil
import subprocess
import tempfile
import threading
import zipfile

ROOT = Path(__file__).resolve().parents[1]


def digest(data):
    return hashlib.sha256(data).hexdigest()


def fixtures(folder, grid):
    zips = []
    sample = folder / "sample.zip"
    with zipfile.ZipFile(sample, "w") as archive:
        archive.writestr("khu vực/", b"")
        archive.writestr("khu vực/đá/trống", b"")
        archive.writestr("khu vực/đá/tầng.bin", bytes(range(256)) * 2050, zipfile.ZIP_DEFLATED)
    for path in (sample, folder / "grid.zip"):
        if path != sample:
            shutil.copyfile(grid, path)
        with zipfile.ZipFile(path) as archive:
            files = {n: digest(archive.read(n)) for n in archive.namelist() if not n.endswith("/")}
            ticks = sum(row.file_size for row in archive.infolist()) // (256 * 1024)
        zips.append(dict(path=str(path), files=files, ticks=ticks, sha256=digest(path.read_bytes())))
    bad = []
    cut = folder / "cut.zip"
    cut.write_bytes(sample.read_bytes()[:-32])
    bad.append(dict(path=str(cut), sha256=digest(cut.read_bytes())))
    for name, entries in (("escape", ["../outside"]), ("duplicate", ["A/a", "a/A"])):
        path = folder / f"{name}.zip"
        with zipfile.ZipFile(path, "w") as archive:
            for entry in entries:
                archive.writestr(entry, b"invalid")
        bad.append(dict(path=str(path), sha256=digest(path.read_bytes())))
    return dict(extract=zips, bad=bad)


def verify_startup(assets, godot):
    with tempfile.TemporaryDirectory() as tmp:
        result = subprocess.run(
            [godot, "--headless", "--path", str(ROOT / "client"), "--script",
             str(ROOT / "scripts/test_startup_image.gd"), "--", str(assets / "http/v2"), tmp],
            env=dict(os.environ, HOME=tmp, XDG_DATA_HOME=tmp),
            timeout=30, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True,
        )
        if result.returncode or "ERROR:" in result.stdout or "PASS startup image" not in result.stdout:
            raise SystemExit(result.stdout)
        print("PASS startup image cache, independent update, network and staging failures")


def verify(folder, assets, godot):
    catalog = json.loads((assets / "http/v2/catalog.json").read_text())
    region = json.loads((assets / "regions/6.json").read_text())
    packs = catalog["packs"]
    files = {p["url"]: assets / "http/v2" / p["url"] for p in packs.values()}
    if "loading" in catalog:
        files["loading.png"] = assets / "http/v2/loading.png"
    for item in (region["grid"], region["images"]):
        files[item["url"]] = assets / item["url"]
    grid = region["grid"]["url"]
    payload = fixtures(folder, files[grid])
    replacement = dict(packs["actors"], sha256="1" * 64)
    wrong = folder / "sample.zip"
    bad_hash = digest(wrong.read_bytes())
    bad_url = f"regions/{bad_hash}.zip"
    files[bad_url] = wrong
    invalid = dict(sha256=bad_hash, url=bad_url, size=wrong.stat().st_size)
    payload.update(invalid_images=invalid, packs=packs, grid=region["grid"], replacement=replacement)
    manifest = folder / "manifest.json"
    manifest.write_text(json.dumps(payload))
    hits = collections.Counter()

    class Handler(BaseHTTPRequestHandler):
        def do_GET(self):
            key = self.path[1:]
            hits[key] += 1
            if key == "catalog.json":
                doc = catalog
                if hits[key] == 2:
                    doc = dict(catalog, version="candidate", packs=dict(packs, actors=replacement))
                data = json.dumps(doc).encode()
            elif key == "regions/offline.json":
                data = json.dumps([region]).encode()
            elif key == "regions/6.json":
                data = json.dumps(region if hits[key] < 3 else dict(region, images=invalid)).encode()
            elif key in files:
                data = files[key].read_bytes()
                if hits[key] == 1 or (key == grid and hits[key] == 3):
                    if key == "actors.zip":
                        data = data[:-64]
                    elif key in ("outfit.zip", grid):
                        data = bytes([data[0] ^ 1]) + data[1:]
            else:
                self.send_error(404)
                return
            self.send_response(200)
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)

        def log_message(self, *_):
            pass

    with ThreadingHTTPServer(("127.0.0.1", 0), Handler) as server:
        origin = "http://127.0.0.1:%d/" % server.server_port
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            result = subprocess.run(
                [godot, "--headless", "--path", str(ROOT / "client"), "--script",
                 str(Path(__file__).with_suffix(".gd").resolve()), "--", origin, str(manifest)],
                env=dict(os.environ, HOME=str(folder), XDG_DATA_HOME=str(folder)),
                timeout=90, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True,
            )
        finally:
            server.shutdown()
            thread.join()
    print(result.stdout, end="")
    assert result.returncode == 0 and "ERROR" not in result.stdout
    assert result.stdout.count("PASS ZIP") == 2
    # The interface kit index is asked for once per valid catalog. This origin has none.
    assert hits.pop("regions/ui.json") == 2, hits
    if "loading" in catalog:
        assert list(hits)[:3] == ["catalog.json", "loading.png", "world.zip"]
        assert hits.pop("loading.png") == 2
    if "intro" in packs:
        assert hits.pop(packs["intro"]["url"], 0) == 1, hits
    assert hits == {"catalog.json": 2, "world.zip": 1, "actors.zip": 8, bad_url: 5, "outfit.zip": 2,
                    "regions/offline.json": 2, "regions/6.json": 3, grid: 4, region["images"]["url"]: 1}, hits
    print("PASS ZIP request counts and cache reuse")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--startup-only", action="store_true")
    parser.add_argument("--assets", type=Path, default=ROOT / "out")
    parser.add_argument("--godot", default=os.getenv("GODOT", "godot"))
    args = parser.parse_args()
    if args.startup_only or (args.assets / "http/v2/loading.png").is_file():
        verify_startup(args.assets.resolve(), args.godot)
    if not args.startup_only:
        with tempfile.TemporaryDirectory() as tmp:
            verify(Path(tmp), args.assets.resolve(), args.godot)
