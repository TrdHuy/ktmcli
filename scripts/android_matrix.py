"""One install, process restarts and a changing loopback origin on a disposable AVD."""

import hashlib
import json
import os
import sys
import subprocess
import time
import zipfile
from npc_case import prepare_case
from pathlib import Path

serial = os.environ["ANDROID_SERIAL"]
assert serial.startswith("emulator-"), "requires a disposable emulator"
pkg = "org.wayfarerlab.audit"
apk = Path(sys.argv[1] if len(sys.argv) > 1 else "out/field.apk")
folder = Path("out/http")
trace = Path("out/requests.log")
digest = hashlib.sha256(apk.read_bytes()).hexdigest()
print("APK", digest, apk.stat().st_size)
with zipfile.ZipFile(apk) as archive:
    files = [p for p in archive.namelist() if p.startswith("assets/")]
    assert not any(
        p.startswith(
            ("assets/tests/", "assets/check.gd", "assets/infra/network/loopback")
        )
        or p.endswith((".zip", ".webp", ".png", "actors.json", "land.bin"))
        for p in files
    )
    assert any("updater.gdc" in p for p in files)
    print("EXPORT", len(files), "entries", [p for p in files if p.endswith(".ctex")])


def adb(*args):
    return subprocess.check_output(["adb", "-s", serial, *args], timeout=90)


def wait(pid, token):
    for _ in range(100):
        lines = adb("logcat", "-d", "-T", os.environ["GODOT_LAUNCH_TIME"], "--pid=" + pid, "-s", "godot").decode()
        if token in lines:
            assert "SCRIPT ERROR" not in lines, lines
            return lines
        time.sleep(0.4)
    raise RuntimeError(lines)


def shot(name):
    Path("out/" + name + ".png").write_bytes(adb("exec-out", "screencap", "-p"))


def launch(mode, version, expected, reason=""):
    adb("shell", "am", "force-stop", pkg)
    (folder / "mode").write_text(mode)
    start = len(trace.read_text().splitlines())
    # A long-running emulator can reuse a PID from an older APK.
    os.environ["GODOT_LAUNCH_TIME"] = adb("shell", "date", "+%s.%3N").decode().strip()
    adb("shell", "am", "start", "-W", "-n", pkg + "/com.godot.game.GodotAppLauncher")
    pid = adb("shell", "pidof", pkg).decode().strip()
    if mode == "v1" and expected:
        wait(pid, "CONFIG_READY v1")
        time.sleep(0.22)
        shot("config-ready")
    if mode in ("bad", "cut") or (mode == "v2" and expected):
        wait(pid, "UPDATE_CONFIRM")
        time.sleep(0.4)
        if mode == "v2":
            shot("update-confirm")
        adb("shell", "input", "tap", "790", "665")
    lines = wait(pid, "VILLAGE_READY")
    requests = [row.split()[1] for row in trace.read_text().splitlines()[start:]]
    marker = "CONTENT phase=ready version=" + version + " reason=" + reason
    print(
        "REUSE APK",
        digest,
        mode,
        pid,
        requests,
        [
            x.split("godot   : ")[-1]
            for x in lines.splitlines()
            if "CONTENT phase=" in x
        ],
    )
    assert marker in lines and requests == ["/catalog.json", *expected], lines
    with open("out/launch.log", "a") as log:
        log.write(lines)
    return pid


if ("package:" + pkg) in adb(
    "shell", "pm", "list", "packages", pkg
).decode().splitlines():
    raise SystemExit("Use a fresh disposable emulator for the cold install test.")
assert b"Success" in adb("install", "--no-incremental", str(apk))
adb("reverse", "tcp:41980", "tcp:41980")
base = adb("shell", "pm", "path", pkg).decode().strip().split(":", 1)[1]


def check_installed():
    assert adb("shell", "sha256sum", base).decode().split()[0] == digest


check_installed()
first = json.loads((folder / "v1/catalog.json").read_bytes())
cold = ["/loading.png"] if "loading" in first else []
cold += ["/world.zip", "/actors.zip"]
if "intro" in first["packs"]:
    cold.append("/intro.zip")
pid = launch("v1", "v1", cold)
time.sleep(0.6)
shot("android")
launch("v1", "v1", [])
launch("v2", "v2", ["/actors.zip"])
launch("bad", "v2", ["/actors.zip"] * 6, "verification actors")
launch("cut", "v2", ["/actors.zip"] * 6, "verification actors")
launch("incompatible", "v2", [], "catalog")
pid = launch("v2", "v2", [])
shot("recovered")
print(
    "PASS cold, restart, single change, wrong digest, short response, invalid schema, recovery"
)

outfit_count = trace.read_text().count("/outfit.zip")
subprocess.run([sys.executable, "scripts/android_touch.py", "out/android"], check=True)
adb("shell", "input", "tap", "1330", "1000")
wait(pid, "OUTFIT_READY")
time.sleep(0.4)
shot("outfit")
pid = launch("v2", "v2", [])
adb("shell", "input", "tap", "1330", "1000")
wait(pid, "OUTFIT_READY")
assert trace.read_text().count("/outfit.zip") == outfit_count + 1
check_installed()
print("PASS optional pack, warm restart and installed APK checksum", digest)

prepare_case(folder)
pid = launch("npc", "npc", ["/world.zip"])
time.sleep(1)
shot("npc")
assert "SCRIPT ERROR" not in wait(pid, "VILLAGE_READY")
launch("v2", "v2", [])
check_installed()
print("PASS zero-frame NPC reached post-draw, restored v2", digest)
