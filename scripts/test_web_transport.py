"""Use a synthetic browser event source to check the WebAssembly network adapter without a backend."""
from functools import partial
from http.server import ThreadingHTTPServer
import json
import os
from pathlib import Path
import shutil
import tempfile
import threading

from playwright.sync_api import sync_playwright
from test_web_gateway import HERE, Quiet, build_site
from test_browser_transport import CASES, reference


EVENTS = """
let active;
class TestSocket extends EventTarget {
  constructor() {
    super();
    active=this;
    this.readyState=0;
    this.bufferedAmount=0;
    this.protocol="";
    queueMicrotask(() => { this.readyState=1; this.deliver(new Event("open")); });
  }
  deliver(event) {
    this.dispatchEvent(event);
    this["on"+event.type]?.(event);
  }
  close() { this.readyState=2; }
}
window.WebSocket=TestSocket;
window.caseCount = cases.length;
window.feedTest = (test, frame) => queueMicrotask(() => {
  const [batches,close] = cases[test];
  for (const count of batches[frame] || [])
    active.deliver(new MessageEvent("message",{data:new ArrayBuffer(count)}));
  if (close && frame===0) {
    active.readyState=3;
    active.deliver(new CloseEvent("close",{code:1000,wasClean:true}));
  }
});
"""


def main():
    expected = reference()
    with tempfile.TemporaryDirectory() as tmp, sync_playwright() as pw:
        root = Path(tmp) / "project"
        site = Path(tmp) / "site"
        site.mkdir()
        folder = Path("src/infra/network/driver")
        (root / folder).mkdir(parents=True)
        for name in ["browser_link", "link", "timing"]:
            shutil.copy(HERE.parent / "client" / folder / (name + ".gd"), root / folder)
        shutil.copy(HERE / "test_web_transport.gd", root / "peer.gd")
        build_site(os.environ.get("G", "godot"), root, site)
        with ThreadingHTTPServer(("127.0.0.1", 0), partial(Quiet, directory=str(site))) as server:
            threading.Thread(target=server.serve_forever, daemon=True).start()
            browser = pw.chromium.launch(executable_path=os.environ.get("CHROMIUM"), args=["--enable-unsafe-swiftshader"])
            try:
                page = browser.new_page()
                page.add_init_script("const cases=" + json.dumps(CASES) + ";\n" + EVENTS)
                errors = []
                page.on("console", lambda m: errors.append(True) if "ERROR:" in m.text else None)
                page.on("pageerror", lambda _: errors.append(True))
                page.goto(f"http://127.0.0.1:{server.server_port}", wait_until="domcontentloaded")
                page.wait_for_function("window.queueResult", timeout=12000)
                actual = json.loads(page.evaluate("window.queueResult"))
                assert not errors and actual == expected, (actual, expected)
                print("PASS Chromium WebAssembly", len(actual), "receive timelines match original JS")
            finally:
                browser.close()
                server.shutdown()


if __name__ == "__main__":
    main()
