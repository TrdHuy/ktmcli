"""Dedicated 1080x1920 API30 AVD with landscape rotation 1."""

import os, math, subprocess as sp, sys, time
from pathlib import Path

prefix = sys.argv[1]
pkg = "org.wayfarerlab.audit"
serial = os.environ["ANDROID_SERIAL"]
assert prefix.startswith("out/") and serial.startswith("emulator-")


def adb(*args):
    return sp.check_output(["adb", "-s", serial, *args], timeout=20)


def shot(tag):
    Path(prefix + "-" + tag + ".png").write_bytes(adb("exec-out", "screencap", "-p"))


def emit(*args):
    assert b"OK" in adb("emu", "event", "send", *args, "0:0:0")


def contact(slot, x, y, new=True):
    values = [f"3:47:{slot}"]
    if new:
        values.append(f"3:57:{191 + slot}")
    emit(
        *values,
        f"3:53:{round((1080 - y) * 32767 / 1080)}",
        f"3:54:{round(x * 32767 / 1920)}",
        "3:58:320",
        "3:48:10",
    )


def release(slot):
    emit(f"3:47:{slot}", "3:57:-1")


assert pkg in next(
    l
    for l in adb("shell", "dumpsys", "window").decode().splitlines()
    if "mCurrentFocus=" in l
)
pid = adb("shell", "pidof", pkg).decode().strip()
shot("idle")
# Android's virtual touchscreen survives an interrupted test and APK reinstall.
# Reset only the two slots used by this disposable emulator test.
release(1)
release(0)
try:
    for d in range(8):
        a = d * math.pi / 4
        contact(0, 246, 859)
        time.sleep(0.08)
        contact(0, 246 - 113 * math.sin(a), 859 + 113 * math.cos(a), False)
        time.sleep(0.22)
        if d == 6:
            contact(1, 1680, 860)
            time.sleep(0.22)
            shot("pair")
            release(1)
            time.sleep(0.85)
        release(0)
        time.sleep(0.18)
finally:
    release(1)
    release(0)
adb("shell", "input", "tap", "1743", "112")
time.sleep(0.45)
shot("swap")
adb("shell", "input", "tap", "1680", "860")
time.sleep(0.3)
shot("hit")
since = os.environ.get("GODOT_LAUNCH_TIME")
window = ["-T", since] if since else []
log = adb("logcat", "-d", *window, "--pid=" + pid, "-s", "godot").decode()
Path(prefix + "-touch.log").write_text(log)
for d in range(8):
    assert f"POSE MeleeWRun heading={d}" in log, d
assert "EQUIPMENT armed=false" in log and "POSE FreeAttack" in log
assert (
    "POSE MeleeWCut heading=6" in log
    and "POSE MeleeWRun heading=6" in log.split("POSE MeleeWCut heading=6")[-1]
)
print("PASS 8 headings, second pointer strike, resumed movement, swap, unarmed")
