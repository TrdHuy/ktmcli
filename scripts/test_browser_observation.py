"""Replay synthetic headless observations through the pinned browser QA bridge offline."""

import json
import os
from pathlib import Path
import subprocess

from inputs import read

HERE = Path(__file__).resolve()
BRIDGE = """
const { runInNewContext } = require('node:vm');
const library = {}, window = {};
const { source, samples } = JSON.parse(require('node:fs').readFileSync(0,'utf8'));
runInNewContext(source, {
    LibraryManager: { library }, mergeInto: Object.assign,
    window, UTF8ToString: input => input,
}, {timeout: 1000});
const states = samples.map(sample => {
    library.KTM_TestObserve(JSON.stringify(sample));
    return window.__ktmObservation;
});
process.stdout.write(JSON.stringify(states));
"""


def run():
    result = subprocess.run([os.getenv("GODOT", "godot"), "--headless", "--path", HERE.parents[1] / "client",
                             "--quit-after", "20", "--script", HERE.with_suffix(".gd"), "--", "--fixture"],
                            check=True, capture_output=True, text=True, timeout=20)
    assert "PASS browser observation" in result.stdout and "ERROR" not in result.stderr, result
    payload = {"source": read("Client", "Assets/Plugins/WebGL/KiemTheTestObservation.jslib").decode(),
               "samples": json.loads(result.stdout.split("QA_FIXTURE ", 1)[1].splitlines()[0])}
    states = json.loads(subprocess.check_output(["node", "-e", BRIDGE], input=json.dumps(payload),
                                                text=True, timeout=10))
    assert payload["samples"] == states
    born, moved, logged_out, resumed = states
    assert born["playing"] and born["role"] == "Test" and (born["map"], born["x"], born["y"]) == (6, 7800, 3400)
    assert moved["playing"] and moved["rid"] == born["rid"] and moved["x"] > 7900 and moved["y"] == 3400
    assert not logged_out["playing"] and logged_out["rid"] == 0 and logged_out["items"] is None
    assert resumed["playing"] and all(resumed[k] == moved[k] for k in ("rid", "map", "x", "y"))
    print("PASS original JS observation bridge, synthetic world, motion, logout and reconnect snapshots")


if __name__ == "__main__":
    run()
