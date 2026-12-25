"""Run the actual web transport against the pinned loopback Gateway in Chromium."""

from base64 import b64decode
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import threading

from playwright.sync_api import sync_playwright
from export_web import export_probe
from inputs import read
from test_gateway import HERE, run
from test_headless_journey import build
from test_windows_vectors import frozen


class Quiet(SimpleHTTPRequestHandler):
    def log_message(self, *_):
        pass


def export(godot, root, site):
    driver = Path("src/infra/network/driver")
    (root / driver).mkdir(parents=True)
    for name in ["browser_link", "link", "wire", "timing", "proto", "layouts", "date_ticks", "legacy_envelope"]:
        shutil.copy(HERE.parent / "client" / driver / (name + ".gd"), root / driver)
    content = root / "src/infra/content"
    content.mkdir()
    shutil.copy(HERE.parent / "client/src/infra/content/legacy_bundle.gd", content)
    shutil.copy(HERE / "windows_vectors.gd", root)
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
    export_probe(root, site, godot, os.environ["GODOT_TPZ"])


def dto_samples(root):
    env = dict(PATH=os.environ["PATH"], HOME=str(root), DOTNET_CLI_TELEMETRY_OPTOUT="1", DOTNET_NOLOGO="1")
    command = build(root, env, HERE / "reference/DtoProbe.cs")
    rows = [json.loads(line) for line in subprocess.check_output(command, env=env, timeout=10).splitlines()]
    # Keep the four original contracts tied to the pinned source, not just to the current serializer.
    pinned = read("Client", "tests/ClientBaseline/DtoTests.cs").decode("utf-8-sig")
    vectors = [bytes.fromhex(h) for h in re.findall(r'WireHex.Decode\("([0-9A-Fa-f]+)"', pinned)]
    probe = read("Client", "tools/WebGLProbe/CodecProbe.cs").decode("utf-8-sig")
    wire = [b64decode(row["wire"], validate=True) for row in rows]
    assert len(rows) == 9 and wire[:4] == vectors[:4] and wire[-1][0] == 0x78
    assert wire[0] == bytes.fromhex(re.search(r'dtoBytes = Hex\("([0-9A-Fa-f]+)"', probe)[1])
    return rows


def check(page, samples, fixture):
    data = json.loads(fixture)
    key = "127.0.0.1:" + str(data["port"])
    page.add_init_script("Object.assign(window," + json.dumps({
        "dtoSamples": json.dumps(samples), "peerPort": data["port"], "gatewayRoutes": {key: data["endpoint"]},
        "gatewayTickets": {key: data["ticket"]}}) + ")")
    page.goto(data["origin"], wait_until="domcontentloaded")
    # Never write the private fixture to the site, JS source, logs or a browser profile.
    assert page.url == data["origin"] + "/"
    page.evaluate("payload => { window.qaFrozen = payload; }", json.dumps(frozen(), separators=(",", ":")))
    page.wait_for_function("window.peerResult === 'pass'", timeout=14000)
    assert page.evaluate("window.dtoCount") == len(samples), "DTO encode/decode mismatch"
    assert page.evaluate("window.frozenPass === true && window.qaFrozen === null"), "Frozen comparison failed"
    print("PASS Chromium WebAssembly DTO vectors", len(samples))
    print("PASS Chromium WebAssembly 4 frozen synthetic envelopes, 6 resource pairs and negative controls")


def main():
    godot = os.environ.get("G", "godot")
    with tempfile.TemporaryDirectory() as tmp, sync_playwright() as pw:
        samples = dto_samples(Path(tmp))
        site = Path(tmp) / "site"
        site.mkdir()
        export(godot, Path(tmp) / "project", site)
        browser = pw.chromium.launch(executable_path=os.environ.get("CHROMIUM"), args=["--enable-unsafe-swiftshader"])
        page = browser.new_page()
        with ThreadingHTTPServer(("127.0.0.1", 23881), partial(Quiet, directory=str(site))) as http:
            threading.Thread(target=http.serve_forever, daemon=True).start()
            try:
                run(godot, partial(check, page, samples))
            finally:
                http.shutdown()
                browser.close()
        print("PASS Chromium WebAssembly browser gateway")


if __name__ == "__main__":
    main()
