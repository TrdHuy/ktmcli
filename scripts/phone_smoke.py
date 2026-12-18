"""Opt-in S23+ milestone login on the QA app, one map screenshot, no device reset."""
import argparse
import json
import os
from pathlib import Path
import re
import signal
import subprocess
import time

from tablet_smoke import PACKAGE, PORTS, Tablet, terminate


def traffic(address):
    peers = json.loads(subprocess.check_output(["tailscale", "status", "--json"], timeout=10))["Peer"]
    peer, = [p for p in peers.values() if address in p.get("TailscaleIPs", [])]
    return peer["RxBytes"], peer["TxBytes"]


class Phone(Tablet):
    model = "SM-S916B"

    def validate_display(self):
        if self.shell("getprop", "ro.product.model").strip() != self.model:
            raise RuntimeError("Expected S23+")
        size = self.shell("wm size")
        if "1080x2340" not in size or "Override" in size:
            raise RuntimeError("Unexpected display dimensions")
        if "mWakefulness=Awake" not in self.shell("dumpsys power | grep mWakefulness="):
            raise RuntimeError("Sleeping phone")
        if "showing=false" not in self.shell("dumpsys window policy | grep -w showing=false"):
            raise RuntimeError("Phone locked")
        if self.shell(f"pidof {PACKAGE} || test $? -eq 1").strip():
            raise RuntimeError("An existing QA session is running")

    def wait(self, marker, limit=90):
        # Filter markers on the remote end. Avoid sending the log buffer over mobile data.
        if not self.pid or not self.pid.isdecimal():
            raise RuntimeError("Missing QA process")
        import shlex
        pattern = marker.replace(r"\d", "[0-9]")
        command = shlex.join(["logcat", "-T", self.since, "--pid=" + self.pid,
                              "-m", "1", "-e", pattern + "|SCRIPT ERROR:", "-s", "godot"])
        try:
            text = self.adb("shell", command, timeout=limit).decode(errors="replace")
        except subprocess.TimeoutExpired:
            raise RuntimeError("Timed out awaiting " + marker) from None
        match = re.search(marker, text)
        if not match or "SCRIPT ERROR:" in text:
            raise RuntimeError("Missing " + marker)
        print("PASS", match.group(), flush=True)
        return match.group()

    def tap(self, x, y):
        # The login canvas is centered at device resolution, the enter button
        # is anchored to the lower right. Refuse every other action.
        points = {(960, 497): (1170, 420), (960, 595): (1170, 535),
                  (960, 762): (1170, 729), (960, 858): (1170, 840),
                  (1808, 1155): (2210, 1028)}
        super().tap(*points[(x, y)])

    def ready(self):
        state = self.wait("VILLAGE_READY|UPDATE_CONFIRM", 480)
        if state == "UPDATE_CONFIRM":
            time.sleep(0.8)
            self.focus()
            super().tap(1001, 697)
            self.wait("VILLAGE_READY", 480)
        self.focus()
        if "2340, 1080" not in self.shell("dumpsys display | grep mCurrentDisplayRect"):
            raise RuntimeError("Expected landscape gameplay")

    def login(self, evidence):
        self.since = self.shell("date", "+%s.000").strip()
        self.shell("am", "start", "-W", "-n", PACKAGE + "/com.godot.game.GodotAppLauncher")
        self.pid = self.shell("pidof", PACKAGE).strip()
        self.ready()
        time.sleep(1)
        self.fill(960, 497, os.environ["QA_USER"])
        self.fill(960, 595, os.environ["QA_PASSWORD"])
        self.tap(960, 762)
        if self.wait("SERVER_LIST_READY|SESSION cmd=101 ", 60) == "SERVER_LIST_READY":
            self.tap(960, 858)
            self.wait("SESSION cmd=101 ", 45)
        time.sleep(2)
        self.tap(1808, 1155)
        self.wait(r"ENTER_OK map=6\b", 180)
        self.wait(r"MAP_PRESENTED map=6 wait_ms=\d+", 240)
        time.sleep(1)
        self.capture(evidence)


def smoke(phone, apk, evidence):
    phone.install(apk)
    before = phone.adb("reverse", "--list").decode().splitlines()
    existing = [line.split()[-2] for line in before if len(line.split()) >= 2]
    try:
        phone.connect()
        try:
            phone.login(evidence)
        finally:
            phone.stop()
            print("PASS QA closed")
    finally:
        for device, host in PORTS.items():
            key = f"tcp:{device}"
            if key in existing:
                continue
            current = phone.adb("reverse", "--list").decode().splitlines()
            if any(line.split()[-2:] == [key, f"tcp:{host}"] for line in current):
                phone.adb("reverse", "--remove", key)


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("--serial", required=True)
    p.add_argument("--apk", required=True, type=Path)
    p.add_argument("--evidence", required=True, type=Path)
    args = p.parse_args()
    for key in ("QA_USER", "QA_PASSWORD"):
        if not re.fullmatch(r"[a-zA-Z0-9_.@-]{1,40}", os.getenv(key, "")):
            p.error("Missing or unsupported " + key)
    os.umask(0o077)
    signal.signal(signal.SIGTERM, terminate)
    address = args.serial.split(":")[0]
    rx, tx = traffic(address)
    try:
        smoke(Phone(args.serial), args.apk, args.evidence)
    finally:
        end_rx, end_tx = traffic(address)
        print("Tailscale peer delta in bytes incl. other traffic", "RX", end_rx-rx, "TX", end_tx-tx)
