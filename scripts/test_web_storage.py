"""Export only the web content and observation modules and reload them in an isolated Chromium context."""

import argparse
import hashlib
import json
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
import os
from pathlib import Path
import shutil
import tempfile
import threading
from zipfile import ZipFile, ZIP_DEFLATED

from playwright.sync_api import sync_playwright

from export_web import build_project

HERE = Path(__file__).resolve().parent


def export(tmp, godot, tpz):
    source = tmp / "source"
    site = tmp / "site"
    site.mkdir()
    content = source / "src/infra/content"
    content.mkdir(parents=True)
    for path in (HERE.parent / "client/src/infra/content").glob("*.gd"):
        shutil.copyfile(path, content / path.name)
    shutil.copyfile(HERE.parent / "client/src/infra/browser_observation.gd", source / "src/infra/browser_observation.gd")
    shutil.copyfile(HERE / "test_web_storage.gd", source / "probe.gd")
    shutil.copyfile(HERE / "test_audio_buffers.gd", source / "audio_buffers.gd")
    (source / "project.godot").write_text("""config_version=5
[application]
config/name="StorageFixture"
run/main_scene="res://probe.tscn"
[display]
window/size/viewport_width=320
window/size/viewport_height=180
[rendering]
renderer/rendering_method="gl_compatibility"
""")
    (source / "probe.tscn").write_text("""[gd_scene load_steps=2 format=3]
[ext_resource type="Script" path="res://probe.gd" id="1"]
[node name="Probe" type="Node"]
script = ExtResource("1")
""")
    # The content modules read files through ktmcore, so the probe loads the same side module as the game.
    core = "src/infra/platform/ktmcore"
    shutil.copytree(HERE.parent / "client" / core, source / core)
    (source / ".godot").mkdir()
    (source / ".godot/extension_list.cfg").write_text(f"res://{core}/ktmbridge.gdextension\n")
    env = dict(PATH=os.environ["PATH"], HOME=str(tmp), XDG_DATA_HOME=str(tmp / "data"))
    build_project(source, site, [godot, "--headless", "--path", str(source)], env, tpz, "debug")
    # Synthetic map metadata and two independent grid buffers. Hash the
    # actual ZIP bytes to exercise the production staging and cache paths.
    points = json.dumps(dict(npc=[], monster=[], gather=[], portal=[])).encode()
    archive = site / "region.zip"
    with ZipFile(archive, "w", compression=ZIP_DEFLATED) as payload:
        payload.writestr("land.bin", bytes(128 * 128))
        payload.writestr("zones.bin", bytes(128 * 128))
        payload.writestr("points.json", points)
    raw = archive.read_bytes()
    (site / "broken.zip").write_bytes(bytes(len(raw)))
    doc = dict(url=archive.name, size=len(raw), sha256=hashlib.sha256(raw).hexdigest())
    (site / "fixture.json").write_text(json.dumps(doc))
    return site, len(raw), 32768 + len(points)


class Quiet(SimpleHTTPRequestHandler):
    def log_message(self, *_):
        pass


def persisted(page):
    # Read the completed transaction before reload, so unload-time sync cannot
    # make an early completion appear successful.
    return page.evaluate("""async () => {
      const read = req => new Promise((ok, fail) => {
        req.onsuccess = () => ok(req.result);
        req.onerror = () => fail(req.error);
      });
      for (const {name} of await indexedDB.databases()) {
        const db = await read(indexedDB.open(name));
        try {
          if (!db.objectStoreNames.contains("FILE_DATA")) continue;
          const store = db.transaction("FILE_DATA").objectStore("FILE_DATA");
          const key = (await read(store.getAllKeys())).find(k => k.endsWith("/content/reload.bin"));
          if (key) return new TextDecoder().decode((await read(store.get(key))).contents);
        } finally {
          db.close();
        }
      }
      return null;
    }""")


def verify(browser, origin, archive_size, live_bytes):
    page = browser.new_page()
    audio = []
    page.on("console", lambda m: audio.append(m.text) if "PASS audio buffers" in m.text else None)
    errors = []
    page.on("pageerror", lambda e: errors.append(str(e)))
    page.on("console", lambda m: errors.append(m.text) if m.type == "error" else None)
    page.route("**/*", lambda route: route.continue_() if route.request.url.startswith(origin) else route.abort())
    requests = []
    page.on("request", lambda request: requests.append(request.url))
    for phase in ("cold", "warm"):
        if phase == "cold":
            page.goto(origin)
        else:
            page.reload()
        try:
            page.wait_for_function("() => window.__ktmObservation?.playing === true", timeout=20000)
        except Exception:
            print(errors[-6:])
            raise
        data = page.evaluate("window.__ktmObservation")
        assert data["scene"] == phase, (data, errors)
        assert data["loading"] == "none" and data["uiIds"] == ["dialog", "role-select"]
        assert data["role"] == "Thử" and (data["rid"],data["map"],data["x"],data["y"]) == (14,6,7800,3400)
        assert data["items"] == [{"id":11,"count":4,"usingSlot":-1}] and data["experience"] == 4455667788
        assert "hidden" not in str(data)
        assert persisted(page) == "persistent-qa"
        assert origin+"expired.zip" not in requests
        assert requests.count(origin + "region.zip") == 1, (requests, errors)
        assert requests.count(origin + "broken.zip") == (5 if phase == "cold" else 10), (requests, errors)
        assert data["peakManagedBundleBytes"] == 16384
        for name in ("resourceBufferPeak", "resourceZipPeak", "resourceMapPeak"):
            assert data[name]["archiveFileBytes"] == archive_size, data
            assert data[name]["totalBytes"] == data[name]["zipOutputBytes"] == live_bytes
        assert data["resourceMapPeak"]["mapBundle"] == "points.json"
        print(f"PASS Wasm {phase}: IndexedDB bytes, deduplicated ZIP, SHA rejection, scene retry and buffer peaks")
    assert not errors, errors
    assert len(audio) == 2, audio
    print("PASS Wasm audio buffers cold and warm")
    page.close()


def denied(browser, origin):
    page = browser.new_page()
    errors = []
    page.on("pageerror", lambda e: errors.append(str(e)))
    page.route("**/*", lambda route: route.continue_() if route.request.url.startswith(origin) else route.abort())
    page.add_init_script("""IDBFactory.prototype.open = () => {
        throw new DOMException("Storage disabled for this fixture", "SecurityError");
    };""")
    page.goto(origin)
    page.wait_for_function("() => window.__ktmObservation?.playing === true", timeout=15000)
    assert page.evaluate("window.__ktmObservation.scene") == "failed"
    assert not errors, errors
    page.close()
    print("PASS Wasm refused IndexedDB does not report success")


def tabs(browser, origin, archive_size):
    context = browser.new_context()
    context.route("**/*", lambda route: route.continue_() if route.request.url.startswith(origin) else route.abort())
    requests, errors = [], []
    context.on("request", lambda request: requests.append(request.url))
    pages = [context.new_page() for _ in range(2)]
    for page in pages:
        page.on("pageerror", lambda e: errors.append(str(e)))
        page.on("console", lambda m: errors.append(m.text) if m.type == "error" else None)
        page.goto(origin + "?race")
    for page in pages:
        page.wait_for_function("() => window.__ktmObservation?.scene === 'boot'", timeout=20000)
    # Only metadata is needed to cross the eviction threshold. Do not allocate 256 MiB.
    pages[0].evaluate("""async size => {
        const cache = await caches.open("temporary-packs-v1");
        for (const [name,n,age] of [["old",size,1],["new",268435456-size,2]]) {
          const response = new Response("fixture",{headers:{"X-Size":String(n),"X-Used":String(age)}});
          await cache.put("/"+name,response);
        }
        await (await caches.open("offline-test")).put("/saved",new Response("saved"));
        // Correct advertised size but wrong bytes must force a new transfer.
        const doc = await (await fetch("/fixture.json")).json();
        await cache.put("/.packs/"+doc.sha256,new Response(new Uint8Array(size),{
            headers:{"X-Size":String(size),"X-Used":"0"}
        }));
    }""", archive_size)
    for page in pages:
        page.evaluate("window.beginPack = true")
    for page in pages:
        page.wait_for_function("() => window.__ktmObservation?.playing === true", timeout=25000)
        assert page.evaluate("window.__ktmObservation.scene") == "cold"
        assert persisted(page) == "persistent-qa"
    assert requests.count(origin + "region.zip") == 1, (requests, errors)
    assert pages[0].evaluate("""async () => {
      const cache = await caches.open("temporary-packs-v1");
      const saved = await (await caches.open("offline-test")).match("/saved");
      return !await cache.match("/old") && !!await cache.match("/new")
          && (await cache.keys()).length===2 && await saved.text()==="saved";
    }""")
    assert not errors, errors
    context.close()
    print("PASS Wasm corrupt entry, concurrent tabs, one download, LRU limit and independent offline namespace")


def scene(browser, origin):
    """#245: a pose pack must reach its actor while the browser is still saving its copy,
    and a save must not read a cache of hundreds of packs one entry at a time."""
    page = browser.new_page()
    errors = []
    page.on("pageerror", lambda e: errors.append(str(e)))
    page.on("console", lambda m: errors.append(m.text) if m.type == "error" else None)
    page.route("**/*", lambda route: route.continue_() if route.request.url.startswith(origin) else route.abort())
    page.add_init_script("""(() => {
        const match = Cache.prototype.match, put = Cache.prototype.put;
        window.reads = 0;
        Cache.prototype.match = function(...args) { window.reads++; return match.apply(this, args); };
        window.seed = async () => {
          const cache = await caches.open("temporary-packs-v1");
          for (let i = 0; i < 300; i++)
            await put.call(cache, "/.packs/old-" + i, new Response("x", {headers:{"X-Size":"1","X-Used":"1"}}));
        };
        const gate = new Promise(done => window.releasePut = done);
        Cache.prototype.put = async function(...args) { window.saving = true; await gate; return put.apply(this, args); };
    })()""")
    page.goto(origin + "?scene")
    page.wait_for_function("() => window.__ktmObservation?.scene === 'boot'", timeout=20000)
    page.evaluate("window.seed().then(() => {window.beginPack = true})")
    page.wait_for_function("() => window.saving", timeout=30000)
    try:
        page.wait_for_function("() => window.__ktmObservation?.playing === true", timeout=10000)
    except Exception:
        raise AssertionError("The pose pack waited for the browser to save its copy") from None
    assert page.evaluate("window.__ktmObservation.scene") == "scene"
    reads = page.evaluate("window.reads")
    assert reads < 10, f"{reads} cache reads for one pack"
    page.evaluate("window.releasePut()")
    page.wait_for_function("""async () => {
      const cache = await caches.open("temporary-packs-v1");
      return (await cache.keys()).length === 301;
    }""", timeout=10000)
    assert not errors, errors
    page.close()
    print(f"PASS Wasm pose pack ready while its copy is saved, {reads} cache reads with 300 packs stored")


def quota(browser, origin):
    page = browser.new_page()
    errors = []
    page.on("pageerror", lambda e: errors.append(str(e)))
    page.on("console", lambda m: errors.append(m.text) if m.type == "error" else None)
    page.route("**/*", lambda route: route.continue_() if route.request.url.startswith(origin) else route.abort())
    page.add_init_script("""Cache.prototype.put = async () => {
        window.quotaTest = true;
        throw new DOMException("Storage full", "QuotaExceededError");
    };""")
    page.goto(origin)
    page.wait_for_function("() => window.__ktmObservation?.playing === true", timeout=20000)
    assert page.evaluate("window.quotaTest && window.__ktmObservation.scene === 'cold'")
    assert persisted(page) == "persistent-qa"
    assert not errors, errors
    page.close()
    print("PASS Wasm quota denial preserves verified pack")


def run():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default=os.getenv("G","godot"))
    parser.add_argument("--tpz", required=True)
    parser.add_argument("--chromium")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as base:
        site, archive_size, live_bytes = export(Path(base), args.godot, args.tpz)
        handler = partial(Quiet, directory=str(site))
        with ThreadingHTTPServer(("127.0.0.1",0), handler) as http, sync_playwright() as p:
            thread = threading.Thread(target=http.serve_forever, daemon=True)
            thread.start()
            try:
                browser = p.chromium.launch(executable_path=args.chromium, headless=True, args=["--enable-unsafe-swiftshader"])
                verify(browser, f"http://127.0.0.1:{http.server_port}/", archive_size, live_bytes)
                denied(browser, f"http://127.0.0.1:{http.server_port}/")
                tabs(browser, f"http://127.0.0.1:{http.server_port}/", archive_size)
                scene(browser, f"http://127.0.0.1:{http.server_port}/")
                quota(browser, f"http://127.0.0.1:{http.server_port}/")
                browser.close()
            finally:
                http.shutdown()
                thread.join()


if __name__ == "__main__":
    run()
