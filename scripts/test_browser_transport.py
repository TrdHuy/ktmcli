"""Replay synthetic WebSocket events through the pinned JS library and the game adapter."""
import os
from pathlib import Path
import subprocess
import tempfile

from inputs import read

REFERENCE = r"""
const assert = require('node:assert/strict');
const source = require('node:fs').readFileSync(0,'utf8');
const api = {};
const env = {
  LibraryManager: { library:api }, mergeInto:Object.assign, UTF8ToString:key=>key,
  ArrayBuffer, Uint8Array, HEAPU8:new Uint8Array(16384), window:{},
  WebSocket:class {
    constructor() { this.readyState = 1; }
    close() { this.readyState = 3; }
  }
};
require("node:vm").runInNewContext(source, env, {timeout:1000});
env.KTWS = api.$KTWS;
const route = source.match(/var routes = window\.(\w+)/)[1];
env.window[route] = {fixture:"ws://127.0.0.1:1/"};
function open() {
  const id = api.KTWS_Open("fixture");
  assert.ok(id > 0);
  return [id,env.KTWS.sockets[id].ws];
}
const [id, ws] = open();
for(let i=0;i<16;i++) ws.onmessage({data:new ArrayBuffer(0)});
ws.onmessage({data:Uint8Array.of(23).buffer});
assert.equal(api.KTWS_Receive(id,0,16384),1);
assert.equal(env.HEAPU8[0],23);
api.KTWS_Close(id);
for (const invalid of ["text", new ArrayBuffer(1048577)]) {
  const [id,ws] = open();
  ws.onmessage({data:Uint8Array.of(3,0,0,0).buffer});
  ws.onmessage({data:Uint8Array.of(106,0,49).buffer});
  ws.onmessage({data:invalid});
  assert.equal(api.KTWS_State(id),3);
  assert.equal(api.KTWS_Receive(id,0,16384),4);
  assert.equal(api.KTWS_Receive(id,4,16384),3);
  assert.deepEqual(Array.from(env.HEAPU8.slice(0,7)), [3,0,0,0,106,0,49]);
  assert.equal(api.KTWS_Receive(id,0,16384),0);
  api.KTWS_Close(id);
}
"""


def main():
    bridge = read("Client", "Assets/Plugins/WebGL/KiemTheSocket.jslib")
    result = subprocess.run(["node", "-e", REFERENCE], input=bridge, capture_output=True, timeout=10)
    if result.returncode:
        raise RuntimeError("Reference queue comparison failed")
    print("PASS original JS empty frames and valid bytes before failed receives")
    here = Path(__file__).resolve().parent
    with tempfile.TemporaryDirectory() as tmp:
        editor = os.environ.get("G", os.environ.get("GODOT", "godot"))
        for script in ("test_browser_link.gd", "test_connection.gd"):
            result = subprocess.run([editor, "--headless", "--path", here.parent / "client", "--quit-after", "1000",
                                     "--script", here / script], env=dict(HOME=tmp, PATH=os.environ["PATH"]),
                                    capture_output=True, timeout=30)
            if result.returncode or b"ERROR:" in result.stderr or b"PASS" not in result.stdout:
                raise RuntimeError(script + " failed: " + result.stderr.decode(errors="replace")[:480])
            print("PASS", script)


if __name__ == "__main__":
    main()
