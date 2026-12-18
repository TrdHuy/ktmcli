#!/usr/bin/env python3
"""Start the released Web game in Chrome and check that it asks the baked origin for its catalog."""
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
import json
from pathlib import Path
import sys
import tempfile
from threading import Thread
import zipfile

from playwright.sync_api import sync_playwright

ORIGIN = json.loads((Path(__file__).parent / "config.json").read_text())["origin"]


class Quiet(SimpleHTTPRequestHandler):
    def log_message(self, *args):
        pass


with tempfile.TemporaryDirectory() as site:
    with zipfile.ZipFile(sys.argv[1]) as archive:
        archive.extractall(site)
    handler = partial(Quiet, directory=site)
    with ThreadingHTTPServer(("127.0.0.1", 0), handler) as server, sync_playwright() as playwright:
        Thread(target=server.serve_forever, daemon=True).start()
        browser = playwright.chromium.launch(channel="chrome", args=["--enable-unsafe-swiftshader"])
        errors = []
        try:
            page = browser.new_page()
            page.on("pageerror", lambda error: errors.append(str(error)))
            page.route(ORIGIN + "**", lambda route: route.abort())
            with page.expect_request(lambda request: request.url.startswith(ORIGIN), timeout=90000) as request:
                page.goto(f"http://127.0.0.1:{server.server_port}/index.html")
            print("PASS the game started and requested", request.value.url)
        finally:
            browser.close()
            server.shutdown()
        if errors:
            raise SystemExit("\n".join(errors))
