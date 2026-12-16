"""Run the actual web transport against the pinned loopback Gateway in Chromium."""

from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import threading
import zipfile

from playwright.sync_api import sync_playwright
from test_gateway import HERE, run


class Quiet(SimpleHTTPRequestHandler):
    def log_message(self, *_):
        pass


def export(godot, root, site):
    driver = Path("infra/network/driver")
    (root / driver).mkdir(parents=True)
    for name in ["browser_link", "link", "wire", "timing", "proto", "layouts", "date_ticks"]:
        shutil.copy(HERE.parent / "client" / driver / (name + ".gd"), root / driver)
    source = (HERE / "test_gateway_peer.gd").read_text()
    (root / "peer.gd").write_text(source.replace("extends SceneTree", "extends Node")
        .replace("func _initialize()", "func _ready()").replace("await process_frame", "await get_tree().process_frame")
        .replace("quit()", "get_tree().quit()"))
    build_site(godot, root, site)


def build_site(godot, root, site):
    (root / "peer.tscn").write_text('[gd_scene load_steps=2 format=3]\n'
        '[ext_resource type="Script" path="res://peer.gd" id="1"]\n'
        '[node name="Peer" type="Node"]\nscript = ExtResource("1")\n')
    (root / "project.godot").write_text('config_version=5\n[application]\nconfig/name="LoopbackPeer"\n'
        'run/main_scene="res://peer.tscn"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
    template = root.parent / "web.zip"
    with zipfile.ZipFile(os.environ["GODOT_TPZ"]) as z:
        template.write_bytes(z.read("templates/web_nothreads_debug.zip"))
    (root / "export_presets.cfg").write_text('[preset.0]\nname="Web"\nplatform="Web"\n'
        'export_filter="all_resources"\ninclude_filter=""\nexclude_filter=""\n[preset.0.options]\n'
        f'custom_template/debug="{template}"\nvariant/thread_support=false\n')
    subprocess.run([godot, "--headless", "--path", str(root), "--export-debug", "Web",
                    str(site / "index.html")], check=True, timeout=90)


def check(page, fixture):
    data = json.loads(fixture)
    key = "127.0.0.1:" + str(data["port"])
    page.add_init_script("Object.assign(window," + json.dumps({
        "peerPort": data["port"], "gatewayRoutes": {key: data["endpoint"]},
        "gatewayTickets": {key: data["ticket"]}}) + ")")
    page.goto(data["origin"], wait_until="domcontentloaded")
    page.wait_for_function("window.peerResult === 'pass'", timeout=14000)


def main():
    godot = os.environ.get("G", "godot")
    with tempfile.TemporaryDirectory() as tmp, sync_playwright() as pw:
        site = Path(tmp) / "site"
        site.mkdir()
        export(godot, Path(tmp) / "project", site)
        browser = pw.chromium.launch(executable_path=os.environ.get("CHROMIUM"), args=["--enable-unsafe-swiftshader"])
        page = browser.new_page()
        with ThreadingHTTPServer(("127.0.0.1", 23881), partial(Quiet, directory=str(site))) as http:
            threading.Thread(target=http.serve_forever, daemon=True).start()
            try:
                run(godot, partial(check, page))
            finally:
                http.shutdown()
                browser.close()
        print("PASS Chromium WebAssembly browser gateway")


if __name__ == "__main__":
    main()
