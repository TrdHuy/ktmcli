"""Replay synthetic WebSocket events through the pinned JS library and the game adapter."""
import json
import os
from pathlib import Path
import subprocess
import tempfile

from inputs import read

# Each entry describes messages received before successive frames, and
# whether the peer closed after the first batch. No real socket is opened.
CASES = [
    ([[524288, 524288]], False),
    ([[614400, 512000]], False),
    ([[983040], [327681]], False),
    ([[983040], [327680]], False),
    ([[7]], True),
    ([[1] * 16], True),
    ([[1] * 17], True),
    ([[1048576, 1]], False),
]


REFERENCE = r"""
const assert = require('node:assert/strict');
const {source, cases} = JSON.parse(require('node:fs').readFileSync(0,'utf8'));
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
// Follow BrowserByteTransport.Poll, including the last, empty read required for EOF.
const timelines = cases.map(([messages, close]) => {
  const [id, ws] = open();
  const result = [];
  for (let frame=0; frame<7; frame++) {
    for (const size of messages[frame] || []) ws.onmessage({data:new ArrayBuffer(size)});
    if (close) ws.readyState = 3;
    const state = api.KTWS_State(id);
    let bytes=0, ended=false;
    for (let slice=0; slice<16; slice++) {
      const count = api.KTWS_Receive(id,0,16384);
      if (!count) { ended=state>=2; break; }
      bytes += count;
    }
    result.push([bytes,ended]);
    if (ended) break;
  }
  api.KTWS_Close(id);
  return result;
});
process.stdout.write(JSON.stringify(timelines));
"""


def reference():
    library = read("Client", "Assets/Plugins/WebGL/KiemTheSocket.jslib").decode()
    transport = read("Client", "Assets/Scripts/FSPlay/GameEngine/Network/WebGL/BrowserByteTransport.cs")
    assert b"new byte[16384]" in transport and b"int budget = 16;" in transport
    payload = json.dumps({"source": library, "cases": CASES}).encode()
    result = subprocess.run(["node", "-e", REFERENCE], input=payload, capture_output=True, timeout=10)
    if result.returncode:
        raise RuntimeError("Reference queue comparison failed")
    return json.loads(result.stdout)


def main():
    assert len(reference()) == len(CASES)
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
