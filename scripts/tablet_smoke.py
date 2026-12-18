"""Real QA only. Keep device settings and app data intact."""

import argparse
import hashlib
import os
import re
import shutil
import signal
import sys
import subprocess
import time
import urllib.request
from pathlib import Path

PACKAGE = "org.wayfarerlab.audit"
PORTS = {41911: 41911, 41970: 41970, 41980: 42980}


class Tablet:
    model = "SM-X236B"

    def __init__(self, serial):
        if not serial or serial.startswith("emulator-"):
            raise ValueError("Choose an authorized tablet explicitly")
        self.cmd = ["adb", "-s", serial]
        self.pid = None

    def adb(self, *args, data=None, timeout=25):
        return subprocess.run(
            [*self.cmd, *args],
            input=data,
            capture_output=True,
            check=True,
            timeout=timeout,
        ).stdout

    def shell(self, *args):
        return self.adb("shell", *args).decode(errors="replace")

    def focus(self):
        if PACKAGE + "/" not in self.shell("dumpsys window | grep mCurrentFocus="):
            raise RuntimeError("App lost foreground")

    def validate_display(self):
        if self.shell("getprop", "ro.product.model").strip() != self.model:
            raise RuntimeError("Unexpected tablet model")
        if "1920, 1200" not in self.shell("dumpsys display | grep mCurrentDisplayRect"):
            raise RuntimeError("Expected landscape tablet")

    def install(self, apk):
        self.validate_display()
        aapt = shutil.which("aapt")
        if not aapt:
            tools = Path(os.environ["ANDROID_HOME"]) / "build-tools"
            aapt = max(tools.glob("*/aapt"), key=lambda path: path.parent.name)
        info = subprocess.check_output(
            [str(aapt), "dump", "badging", str(apk)], text=True
        )
        if not info.startswith(f"package: name='{PACKAGE}' ") or not re.search(
            "^native-code: .*'arm64-v8a'", info, re.MULTILINE
        ):
            raise RuntimeError("Expected the ARM64 QA application")
        digest = hashlib.sha256(apk.read_bytes()).hexdigest()
        print("APK", digest, flush=True)
        old = (
            self.shell("pm", "path", PACKAGE).strip()
            if self.shell("pm", "list", "packages", PACKAGE).strip()
            else ""
        )
        if old:
            path = old.splitlines()[0].removeprefix("package:")
            if not re.fullmatch(r"/data/app/[-a-zA-Z0-9_~/=+.]+/base.apk", path):
                raise RuntimeError("Unexpected package path")
            if self.shell("sha256sum", path).startswith(digest):
                print("Reuse APK", flush=True)
                return
        if b"Success" not in self.adb(
            "install", "--no-incremental", "-r", str(apk), timeout=210
        ):
            raise RuntimeError("Install failed")
        print("APK installed", flush=True)

    def connect(self):
        with urllib.request.urlopen(
            f"http://127.0.0.1:{PORTS[41980]}/catalog.json", timeout=6
        ) as r:
            if r.status != 200:
                raise RuntimeError("CDN unavailable")
        rules = [
            line.split()[-2:]
            for line in self.adb("reverse", "--list").decode().splitlines()
            if line
        ]
        for device, host in PORTS.items():
            pair = [f"tcp:{device}", f"tcp:{host}"]
            if pair not in rules:
                self.adb("reverse", "--no-rebind", *pair)

    def wait(self, marker, limit=90):
        deadline = time.monotonic() + limit
        while time.monotonic() < deadline:
            log = self.shell(
                "logcat", "-d", "-T", self.since, f"--pid={self.pid}", "-s", "godot"
            )
            if "SCRIPT ERROR:" in log:
                raise RuntimeError("Godot runtime error")
            match = re.search(marker, log)
            if match:
                print("PASS", match.group(), flush=True)
                return match.group()
            time.sleep(1)
        raise RuntimeError("Missing " + marker)

    def tap(self, x, y):
        self.focus()
        self.shell("input", "tap", str(x), str(y))
        time.sleep(0.7)

    def fill(self, x, y, value):
        if not re.fullmatch(r"[a-zA-Z0-9_.@-]{1,40}", value):
            raise ValueError("Unsupported QA input")
        self.tap(x, y)
        self.focus()
        # A remembered account is already in the form.
        self.shell("input", "keyevent", "123", *["67"] * 40)
        self.focus()
        self.adb("shell", "-T", data=("input text " + value + "\n").encode())
        time.sleep(0.6)
        if "mInputShown=true" in self.shell("dumpsys input_method | grep mInputShown="):
            self.focus()
            self.shell("input", "keyevent", "4")
            time.sleep(0.9)

    def capture(self, path):
        self.focus()
        if path:
            path.write_bytes(self.adb("exec-out", "screencap", "-p"))

    def stop(self):
        if self.shell("getprop", "ro.product.model").strip() != self.model:
            raise RuntimeError("Unexpected tablet during cleanup")
        self.shell("am", "force-stop", PACKAGE)
        # pidof exits 1 when no matching process exists.
        for _ in range(10):
            if not self.shell(f"pidof {PACKAGE} || test $? -eq 1").strip():
                self.pid = None
                return
            time.sleep(0.2)
        raise RuntimeError("QA application is still running")

    def start(self, guest=None, perf=False, login_audio=False, remembered=False):
        self.since = self.shell("date", "+%s.000").strip()
        self.start_since = self.since
        self.shell(
            "am",
            "start",
            "-W",
            "-S",
            "-n",
            PACKAGE + "/com.godot.game.GodotAppLauncher",
            *(["--ez", "ktmLoadPerf", "true"] if perf else []),
        )
        self.pid = self.shell("pidof", PACKAGE).strip()
        if not self.pid.isdecimal():
            raise RuntimeError("Application did not start")
        self.wait("VILLAGE_READY", 220)
        time.sleep(1)
        self.capture(guest)
        if login_audio:
            self.wait("QA_LOGIN_MUSIC_STARTED", 45)
        if not remembered:
            self.fill(960, 497, os.environ["QA_USER"])
            self.fill(960, 595, os.environ["QA_PASSWORD"])
        self.tap(960, 762)
        stage = self.wait("SERVER_LIST_READY|SESSION cmd=101 ", 45)
        if stage == "SERVER_LIST_READY":
            time.sleep(0.8)
            self.tap(960, 858)
            self.wait("SESSION cmd=101 ", 25)
        time.sleep(2)
        self.tap(1808, 1155)
        entry = self.wait(r"ENTER_OK map=\d+", 180)
        self.wait(r"MAP_PRESENTED " + entry.split()[1] + r" wait_ms=\d+", 90)
        time.sleep(0.6)
        self.focus()

        return int(entry.split("=")[1])

    def walk_through_gate(self, src, dest, x, y, evidence):
        self.since = self.shell("date", "+%s.000").strip()
        self.tap(1067, 75)
        self.wait(rf"PREVIEW_READY {src}\b", 45)
        time.sleep(0.6)
        self.fill(723, 1126, str(x))
        self.fill(960, 1126, str(y))
        self.tap(1196, 1126)
        self.wait(rf"MAP_ROUTE {src}\b", 6)
        self.tap(1783, 62)
        self.wait(rf"MAP_PRESENTED map={dest} wait_ms=\d+", 115)
        time.sleep(1.6)
        if evidence:
            self.capture(evidence.with_name(f"{evidence.stem}-gate-{dest}.png"))

    def gate_rounds(self, region, count, evidence, perf):
        if region != 6:
            raise RuntimeError("The gate journey requires starting on map 6")
        for index in range(count):
            print(f"Gates {index + 1}/{count}", flush=True)
            for leg in ((6, 28, 151, 231), (28, 6, 465, 47)):
                self.walk_through_gate(*leg, evidence if index == 0 else None)
                self.verify_perf(perf)
        print(f"PASS gate transfers {count * 2}", flush=True)

    def verify_framing(self, mode, navigation=False, tcp=False):
        lines = self.shell("logcat", "-d", "-T", self.start_since, f"--pid={self.pid}", "-s", "godot")
        verify_framing_log(lines, mode)
        if tcp:
            verify_tcp_log(lines)
            print("PASS KTM_TCP native TX RX and dispatch", flush=True)
        if navigation:
            if any("KTM_ROUTE "+error in lines for error in ("missing","invalid","mismatch")):
                raise RuntimeError("Native routing failed or disagreed with the reference")
            if f"KTM_ROUTE {mode} cells" not in lines:
                raise RuntimeError("Missing native grid route marker")
            print(f"PASS KTM_ROUTE {mode} cells", flush=True)

        print(f"PASS KTM_FRAME {mode} TX RX", flush=True)

    def verify_perf(self, enabled):
        lines = self.shell(
            "logcat", "-d", "-T", self.since, f"--pid={self.pid}", "-s", "godot"
        ).splitlines()
        entries = [
            line.split("[KTMLoadPerf] ", 1)[1]
            for line in lines
            if "[KTMLoadPerf] " in line
        ]
        if not enabled:
            if entries:
                raise RuntimeError("Unexpected load trace without opt-in")
            print("PASS load trace disabled", flush=True)
            return
        for marker in (
            "stage=server_receive",
            "stage=resources",
            "stage=overlay_closed",
            "result=world_frame",
        ):
            if not any(marker in line for line in entries):
                raise RuntimeError("Missing performance event " + marker)
        for line in entries:
            if re.fullmatch(r"[a-zA-Z_0-9= -]+", line) or re.fullmatch(
                r"flow=\d+ stage=portal_check gate=\d+ attempt=\d+ "
                r"distance=\d+\.\d{2} radius=\d+\.\d{2}",
                line,
            ):
                print("PERF", line, flush=True)
        print("PASS load trace enabled", flush=True)

    def inspect_team(self, path):
        self.tap(348, 214)
        self.wait("TEAM_PANEL_OPEN", 15)
        time.sleep(0.4)
        self.capture(path)
        self.tap(1704, 150)
        self.wait("TEAM_PANEL_CLOSED", 10)

    def inspect_portraits(self, path):
        # Inspect the current QA profile without tapping a replacement portrait.
        self.tap(108, 120)
        self.wait("QA_PROFILE_OPEN", 12)
        self.tap(595, 435)
        self.wait("QA_PICKER_OPEN", 10)
        time.sleep(0.5)
        self.capture(path)
        self.focus()
        self.shell("input", "swipe", "962", "730", "961", "535", "460")
        self.wait("QA_PICKER_SCROLLED", 8)
        time.sleep(0.6)
        self.capture(path.with_name(path.stem + "-scroll.png"))
        self.tap(1218, 469)
        self.wait("QA_PICKER_CLOSED", 8)
        self.tap(1317, 302)
        self.wait("QA_PROFILE_CLOSED", 8)

    def inspect_chat(self):
        # Centered panel, blank draft. No keyboard, text entry or screenshots.
        self.tap(636, 1110)
        self.wait("QA_CHAT_OPEN", 10)
        # Chat uses the 1280-wide logical canvas at 1.5x on this tablet.
        self.tap(1497, 248)
        self.wait("QA_CHAT_CLOSED", 10)

    def inspect_settings(self, path):
        # SM-X236B landscape. Reuse the open bottom bar for the bag journey.
        self.tap(1856, 683)
        self.tap(1859, 1150)
        self.capture(path)
        # The centered panel moves by half the extra height, unlike the bottom bar.
        self.tap(1590, 217)

    def open_bag(self, expand=True):
        if expand:
            self.tap(1856, 683)
        self.tap(1754, 778)
        self.wait(r"BAG_OPEN slots=\d+ visible=\d+", 10)
        time.sleep(0.6)
        self.focus()



def verify_tcp_log(lines):
    if lines.count("KTM_TCP native TX RX") < 2 or "KTM_FRAME native dispatch" not in lines:
        raise RuntimeError("Missing native TCP or dispatch markers")


def verify_social_log(lines):
    if re.search(r"KTM_(?:CONTACTS|TEAM) (?:mismatch|missing|invalid)", lines):
        raise RuntimeError("Social state mismatch")
    for marker in ("KTM_TEAM native SNAPSHOT", "KTM_CONTACTS native REQUEST", "KTM_CONTACTS native SNAPSHOT"):
        if marker not in lines:
            raise RuntimeError("Missing " + marker)


def verify_session_log(lines):
    if re.search(r"KTM_(?:WORLD_LOGIN|ENTRY|GATES|CLOCK|SKILL_TREE|TRAVEL|GEAR|TEAM|CONTACTS|TASKS) (?:mismatch|invalid|missing)", lines):
        raise RuntimeError("Core session mismatch or missing extension")
    roster = "KTM_WORLD_LOGIN native 20 100 101 ROSTER"
    steps = (roster, "KTM_ENTRY native 104", "KTM_ENTRY native 105",
             "KTM_CLOCK native 105", "KTM_ENTRY native 106 READY",
             "KTM_SKILL_TREE native groups", "KTM_GATES native map=28", "KTM_GATES native map=6")
    for marker in steps[:3]:
        if lines.count(marker) != 1:
            raise RuntimeError("Expected one successful login step: " + marker)
    for step in steps:
        match = re.search(re.escape(step) + r"\b", lines)
        if not match:
            raise RuntimeError("Missing or out of order: " + step)
        lines = lines[match.end():]


def verify_framing_log(lines, mode):
    if "KTM_FRAME mismatch" in lines or "KTM_FRAME missing" in lines:
        raise RuntimeError("Native framing failed or disagreed with the reference")
    for direction in ("TX", "RX"):
        if f"KTM_FRAME {mode} {direction}" not in lines:
            raise RuntimeError(f"Missing {mode} framing marker for {direction}")


def exercise(device, args):
    region = device.start(args.guest, args.perf, args.login_audio, args.remembered)
    device.capture(args.evidence)
    if args.team or args.team_image:
        device.inspect_team(args.team_image)
    if getattr(args, "core_social", False) is True:
        # Open the list only. Avoid player details, invitations and screenshots of contacts.
        device.tap(1856, 683)
        device.tap(1859, 966)
        device.wait("KTM_CONTACTS native SNAPSHOT", 15)
        device.tap(1490, 247)
        trace = device.shell("logcat", "-d", "-T", device.start_since, f"--pid={device.pid}", "-s", "godot")
        verify_social_log(trace)
        print("PASS native contacts and team", flush=True)
        return
    if args.portrait_image:
        device.inspect_portraits(args.portrait_image)
    if args.chat:
        device.inspect_chat()
    if args.settings_image:
        device.inspect_settings(args.settings_image)
    device.open_bag(expand=not args.settings_image)
    if args.evidence:
        bag = args.evidence.with_name(args.evidence.stem + "-bag.png")
        device.capture(bag)
    if args.item_image:
        # First cell on the dedicated landscape profile. Finish without tapping
        # any tooltip action, even when the selected item has a different type.
        device.tap(603, 373)
        device.wait("BAG_SELECTED", 10)
        device.capture(args.item_image)
        device.verify_perf(args.perf)
        return
    device.tap(1373, 191)
    if getattr(args, "core_session", False) is True:
        # The tablet is still showing the shortcut row. Never tap allocation or save.
        device.tap(1859, 778)
        device.wait("KTM_SKILL_TREE native groups", 10)
        if args.evidence:
            device.capture(args.evidence.with_name(args.evidence.stem + "-skills.png"))
        device.tap(1704, 149)
    device.verify_perf(args.perf)

    if args.gates:
        device.gate_rounds(region, args.gate_rounds or 1, args.evidence, args.perf)
    if args.clock:
        device.wait("QA_CLOCK_SENT 831", 150)
        device.focus()


def run(device, args):
    device.install(args.apk)
    device.connect()
    try:
        exercise(device, args)
        if getattr(args, "framing", None):
            device.verify_framing(args.framing, args.navigation, args.native_tcp)
        if getattr(args, "core_session", False) is True:
            trace = device.shell("logcat", "-d", "-T", device.start_since, f"--pid={device.pid}", "-s", "godot")
            verify_session_log(trace)
            print("PASS native login, entry, clock, skill tree and gates 28/6", flush=True)
    finally:
        failure = sys.exc_info()[1]
        try:
            device.stop()
        except Exception as cleanup:
            if failure is None:
                raise
            print(f"Tablet cleanup failed ({type(cleanup).__name__})", file=sys.stderr)


def terminate(signum, _frame):
    raise SystemExit(128 + signum)


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("--serial", required=True)
    p.add_argument("--content-port", type=int, default=PORTS[41980], help="Host port of the content server")
    p.add_argument("--native-tcp", action="store_true", help="Require transport markers from both QA connections")
    p.add_argument("--navigation", action="store_true", help="Require a native route across grid cells")
    p.add_argument("--framing", choices=("native",))
    p.add_argument(
        "--perf",
        action="store_true",
        help="Require opt-in development build load timings",
    )
    p.add_argument("--apk", type=Path, required=True)
    p.add_argument(
        "--team",
        action="store_true",
        help="Inspect the party without creating or joining one",
    )
    p.add_argument(
        "--gates",
        action="store_true",
        help="Move a dedicated QA character through gates 6 to 28 and back",
    )
    p.add_argument(
        "--gate-rounds", type=int, metavar="N",
        help="Repeat the round trip N times with --gates, saving only the first pair",
    )
    p.add_argument("--item-image", type=Path, help="Inspect the first bag slot and end without using the item")
    p.add_argument("--team-image", type=Path)
    p.add_argument("--settings-image", type=Path, help="Open and cancel settings without saving")
    p.add_argument("--evidence", type=Path)
    p.add_argument(
        "--guest",
        type=Path,
        help="Capture blank login only on a dedicated test profile",
    )
    p.add_argument("--chat", action="store_true", help="Open chat and close an empty draft")
    p.add_argument("--clock", action="store_true", help="Wait for the first two-minute 831 sample")
    p.add_argument("--portrait-image", type=Path, help="Open, scroll and close the portrait picker")
    p.add_argument("--remembered", action="store_true", help="Sign in with the account saved by the previous run")
    p.add_argument("--login-audio", action="store_true", help="Require playback before entering credentials")
    p.add_argument("--core-session", action="store_true", help="Verify QA native login, skill tree and gate decisions")
    p.add_argument("--core-social", action="store_true", help="Read-only native team and contact checks only")
    args = p.parse_args()
    PORTS[41980] = args.content_port
    if args.core_social:
        if any((args.gates, args.navigation, args.core_session, args.guest, args.item_image,
                args.portrait_image, args.settings_image, args.chat, args.clock, args.login_audio, args.perf)):
            p.error("--core-social is a focused read-only check")
        args.team = True
    if args.core_session and not (args.native_tcp and args.navigation and args.gates):
        p.error("--core-session requires --native-tcp --navigation --gates")
    if args.native_tcp and args.framing != "native":
        p.error("--native-tcp requires --framing native")
    if args.navigation and not (args.framing and args.gates):
        p.error("--navigation requires --framing and --gates")
    if args.item_image and (args.gates or args.clock):
        p.error("--item-image ends the run before gates and clock checks")
    if args.gate_rounds is not None and (not args.gates or args.gate_rounds < 1):
        p.error("--gate-rounds requires --gates and a positive count")
    if (args.chat or args.clock or args.login_audio or args.portrait_image) and not args.perf:
        p.error("Chat, clock, login audio and portrait checks require --perf with the QA build")
    os.umask(0o077)
    for key in ("QA_USER", "QA_PASSWORD"):
        if not re.fullmatch(r"[a-zA-Z0-9_.@-]{1,40}", os.getenv(key, "")):
            p.error("Missing or unsupported " + key)
    signal.signal(signal.SIGTERM, terminate)
    run(Tablet(args.serial), args)
