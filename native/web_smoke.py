"""Use the hosted runner's Chrome to exercise the exported WASM side module."""
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from threading import Thread

from playwright.sync_api import sync_playwright

handler = partial(SimpleHTTPRequestHandler, directory="out/core/web")
with ThreadingHTTPServer(("127.0.0.1", 0), handler) as server, sync_playwright() as playwright:
    Thread(target=server.serve_forever, daemon=True).start()
    browser = playwright.chromium.launch(channel="chrome", args=["--enable-unsafe-swiftshader"])
    try:
        page = browser.new_page()
        page.on("console", lambda message: print(message.text))
        page.on("pageerror", lambda error: print(error))
        marker = "KTMCORE_PASS api=1 platform=Web arch=wasm32"
        with page.expect_console_message(lambda message: marker in message.text, timeout=60000):
            page.goto(f"http://127.0.0.1:{server.server_port}")
    finally:
        browser.close()
        server.shutdown()
