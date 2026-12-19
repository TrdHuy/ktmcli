#!/usr/bin/env python3
import argparse
import base64
import datetime as dt
import json
import os
from pathlib import Path
import plistlib
import signal
import socket
import subprocess as sp
import tempfile
import time
import urllib.request
import zipfile

ROOT = Path.home() / ".local/share/kt-ios"
CONFIG = ROOT / "config.json"
STATE = ROOT / "status"
CURRENT = ROOT / "current"
BLOCK = ROOT / "renewal-error"
FORCE = ROOT / "renew-request"
PLUME = ROOT / "plumesign-linux-x86_64"
UNIT = "kt-ios.service"


def save(path, content):
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as f:
        f.write(content.encode())
    os.replace(f.name, path)


def report(message):
    if not STATE.exists() or STATE.read_text() != message:
        save(STATE, message)
        print(message, flush=True)


def failure(output):
    text = output.lower()
    if any(word in text for word in ("locked", "passwordprotected", "passcode")):
        return "Hãy mở khóa iPhone."
    if any(word in text for word in ("2fa", "otp", "login", "authentication", "session expired", "no account")):
        return "Cần đăng nhập hoặc OTP. Chạy kt-ios login rồi kt-ios renew."
    if "developer mode" in text:
        return "Bật Developer Mode trong Quyền riêng tư & Bảo mật, khởi động lại và xác nhận."
    return "Chưa rõ nguyên nhân."


def run(*args, timeout=60):
    result = sp.run(args, stdin=sp.DEVNULL, stdout=sp.PIPE, stderr=sp.STDOUT,
                    text=True, errors="replace", timeout=timeout, env=dict(os.environ, RUST_LOG="error"))
    if result.returncode:
        raise RuntimeError(Path(args[0]).name + " lỗi. " + failure(result.stdout))
    return result.stdout.strip()


def devices():
    if not Path("/run/usbmuxd").exists():
        return []
    return run("idevice_id", "-l", timeout=5).splitlines()


def ios(cfg, *args):
    return [ROOT / "ios", *args, "--udid=" + cfg["udid"]]


def inspect_device(cfg):
    uid = cfg["udid"]
    if uid not in devices():
        raise RuntimeError("Chờ iPhone đã chọn qua USB. Kiểm tra cáp và usbmuxd.")
    try:
        run("idevicepair", "-u", uid, "validate", timeout=8)
    except RuntimeError as err:
        raise RuntimeError("Mở khóa, chọn Tin cậy và chạy lại setup. " + str(err)) from err
    model, version = (run("ideviceinfo", "-u", uid, "-k", key, timeout=8)
                      for key in ("ProductType", "ProductVersion"))
    if model not in ("iPhone10,2", "iPhone10,5") or not version.startswith("16."):
        raise RuntimeError("Cần iPhone 8 Plus iOS 16.x.")
    mode = json.loads(run(*ios(cfg, "devmode", "get")).splitlines()[-1])
    if not mode["DeveloperModeEnabled"]:
        run(*ios(cfg, "devmode", "reveal"))
        raise RuntimeError(failure("developer mode"))
    return f"{model} iOS {version} …{uid[-4:]}"


def profile(ipa, cfg, folder):
    with zipfile.ZipFile(ipa) as archive:
        entry, = [n for n in archive.namelist() if n.endswith(".app/embedded.mobileprovision")]
        data = archive.read(entry)
        info = plistlib.loads(archive.read(entry.rsplit("/", 1)[0] + "/Info.plist"))
    path = folder / "profile"
    path.write_bytes(data)
    result = sp.run(["openssl", "cms", "-verify", "-noverify", "-inform", "DER", "-in", path],
                    stdout=sp.PIPE, stderr=sp.DEVNULL, check=True)
    doc = plistlib.loads(result.stdout)
    team = doc["TeamIdentifier"][0]
    bundle = info["CFBundleIdentifier"]
    if (not team.isalnum() or bundle != cfg["bundle"] or cfg["udid"] not in doc["ProvisionedDevices"]
            or doc["Entitlements"]["application-identifier"] != team + "." + bundle):
        raise RuntimeError("Profile không khớp team, bundle hoặc thiết bị.")
    return {"team": team, "bundle": bundle, "expires": doc["ExpirationDate"].isoformat() + "Z"}


def due(meta, hours, now):
    return dt.datetime.fromisoformat(meta["expires"]) <= now + dt.timedelta(hours=hours)


def prepare(cfg, folder, old):
    temp = folder / "intermediate.ipa"
    try:
        run(PLUME, "sign", "--apple-id", "--package", ROOT / "runner.ipa",
            "--custom-identifier", cfg["bundle"], "--output", temp, timeout=150)
    except RuntimeError as err:
        raise RuntimeError("Apple/PlumeSign chưa cấp profile. " + str(err) + " Kiểm tra phiên test và hạn mức.") from err
    meta = profile(temp, cfg, folder)
    if old and old["team"] != meta["team"]:
        raise RuntimeError("Team ký đã thay đổi.")
    key = Path(os.getenv("XDG_CONFIG_HOME", Path.home() / ".config")) / "PlumeImpactor/keys" / meta["team"] / "key.pem"
    final = folder / "signed.ipa"
    run(*ios(cfg, "sign", "app", "--path=" + str(ROOT / "runner.ipa"),
             "--profile=" + str(folder / "profile"), "--p12file=" + str(key),
             "--bundleid=" + meta["bundle"], "--output=" + str(final)))
    if profile(final, cfg, folder) != meta or due(meta, 0, dt.datetime.now(dt.timezone.utc)):
        raise RuntimeError("Profile hết hạn hoặc thay đổi sau ký.")
    return meta


def request(cfg, route):
    with urllib.request.build_opener(urllib.request.ProxyHandler({})).open(
            f"http://127.0.0.1:{cfg['port']}/{route}", timeout=5) as response:
        return json.load(response)["value"]


def ready(cfg):
    try:
        return request(cfg, "status").get("ready") is True
    except (OSError, ValueError, AttributeError, KeyError):
        return False


class Runner:
    def __init__(self, cfg):
        self.cfg = cfg
        self.children = []

    def stop(self):
        for child in self.children:
            if child.poll() is None:
                child.terminate()
        for child in self.children:
            try:
                child.wait(timeout=3)
            except sp.TimeoutExpired:
                child.kill()
                child.wait()
        self.children.clear()

    def healthy(self):
        return len(self.children) == 2 and all(p.poll() is None for p in self.children) and ready(self.cfg)

    def start(self, meta):
        self.stop()
        cfg = self.cfg
        with socket.socket() as probe:
            probe.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
            probe.bind(("127.0.0.1", cfg["port"]))
        commands = [
            ["iproxy", "-u", cfg["udid"], "-s", "127.0.0.1", str(cfg["port"]) + ":8100"],
            ios(cfg, "runwda", "--bundleid=" + meta["bundle"], "--testrunnerbundleid=" + meta["bundle"],
                "--xctestconfig=WebDriverAgentRunner.xctest")]
        for command in commands:
            self.children.append(sp.Popen(command, stdout=sp.DEVNULL, stderr=sp.DEVNULL))
        for _ in range(25):
            time.sleep(1)
            if self.healthy():
                return
            if any(p.poll() is not None for p in self.children):
                break
        self.stop()
        raise RuntimeError("WDA chưa sẵn sàng. Kiểm tra mở khóa, Tin cậy nhà phát triển và Enable UI Automation.")


def current():
    if CURRENT.exists():
        return json.loads((CURRENT / "metadata.json").read_text())


def publish(folder, meta):
    save(folder / "metadata.json", json.dumps(meta))
    link = ROOT / "pending-link"
    link.unlink(missing_ok=True)
    link.symlink_to(folder)
    os.replace(link, CURRENT)


def renew(runner, old):
    cfg = runner.cfg
    folder = Path(tempfile.mkdtemp(dir=ROOT, prefix="build-"))
    meta = prepare(cfg, folder, old)
    if old and meta["expires"] <= old["expires"]:
        raise RuntimeError("Apple chưa cấp hạn mới. Giữ bản hiện tại, kiểm tra lại trước khi hết hạn.")
    runner.stop()
    try:
        run(*ios(cfg, "install", "--path=" + str(folder / "signed.ipa")), timeout=150)
        runner.start(meta)
        publish(folder, meta)
    except Exception:
        runner.stop()
        if old and not due(old, 0, dt.datetime.now(dt.timezone.utc)):
            run(*ios(cfg, "install", "--path=" + str(CURRENT / "signed.ipa")), timeout=150)
            runner.start(old)
        raise


def reason(error):
    if isinstance(error, RuntimeError):
        return str(error)
    if isinstance(error, sp.TimeoutExpired):
        return "Quá thời gian chờ công cụ."
    if isinstance(error, OSError) and error.errno == 98:
        return "Cổng localhost đang bận. Kiểm tra cấu hình."
    return type(error).__name__ + ": chưa xác định được nguyên nhân."


def supervise(cfg):
    runner = Runner(cfg)
    delay = 2
    try:
        while True:
            try:
                if cfg["udid"] not in devices():
                    runner.stop()
                    report("Chờ iPhone đã chọn qua USB. Kiểm tra cáp và usbmuxd.")
                    time.sleep(2)
                    delay = 2
                    continue
                meta = current()
                forced = FORCE.exists()
                needs = not meta or due(meta, cfg["renew_hours"], dt.datetime.now(dt.timezone.utc))
                healthy = runner.healthy()
                if runner.children and not healthy:
                    report("WDA hoặc forward bị ngắt. Đang nối lại, kiểm tra USB và mở khóa.")
                if not healthy or forced or (needs and not BLOCK.exists()):
                    model = inspect_device(cfg)
                    if "image signature" not in run(*ios(cfg, "image", "list")):
                        run(*ios(cfg, "image", "auto", "--basedir=" + str(ROOT / "images")), timeout=180)
                    if forced or (needs and not BLOCK.exists()):
                        FORCE.unlink(missing_ok=True)
                        report("Đang chuẩn bị profile và kiểm tra WDA.")
                        try:
                            renew(runner, meta)
                            BLOCK.unlink(missing_ok=True)
                            meta = current()
                        except Exception as err:
                            save(BLOCK, reason(err))
                    if not meta or due(meta, 0, dt.datetime.now(dt.timezone.utc)):
                        raise RuntimeError(BLOCK.read_text() if BLOCK.exists() else "Cần kt-ios renew.")
                    if not runner.healthy():
                        runner.start(meta)
                locked = request(cfg, "wda/locked")
                report(("Hãy mở khóa iPhone. " if locked else "WDA sẵn sàng. ") + model)
                delay = 2
                time.sleep(4)
            except Exception as err:
                runner.stop()
                report(reason(err))
                time.sleep(delay)
                delay = min(60, delay * 2)
    finally:
        runner.stop()


def main():
    os.umask(0o077)
    os.environ["PATH"] = str(ROOT / "deps/usr/bin") + ":" + os.environ["PATH"]
    parser = argparse.ArgumentParser()
    parser.add_argument("action", choices="setup login start stop restart status screenshot log profile renew supervise".split())
    parser.add_argument("--udid")
    parser.add_argument("--output", default="iphone.png")
    args = parser.parse_args()
    action = args.action
    if action == "login":
        os.environ["PLUMESIGN_BIN"] = str(PLUME)
        os.environ["RUST_LOG"] = "warn"
        os.execv(ROOT / "login.sh", ["login.sh"])
    if action == "log":
        os.execlp("journalctl", "journalctl", "--user", "-u", UNIT, "-n", "35", "--no-pager")
    if action in ("start", "stop", "restart"):
        sp.run(["systemctl", "--user", action, UNIT], check=True)
        return
    if action == "setup" and not CONFIG.exists():
        ids = devices()
        uid = args.udid or (ids[0] if len(ids) == 1 else None)
        if not uid or uid not in ids:
            raise RuntimeError("Cắm đúng một iPhone hoặc chọn --udid từ idevice_id -l.")
        save(CONFIG, json.dumps(dict(udid=uid, bundle="org.synclab.ktqa180.xctrunner", port=8100, renew_hours=24)))
    if not CONFIG.exists():
        raise RuntimeError("Chạy setup.sh trước.")
    cfg = json.loads(CONFIG.read_text())
    if action == "setup":
        if args.udid and args.udid != cfg["udid"]:
            raise RuntimeError("Đã ghim thiết bị khác. Kiểm tra config.json.")
        if cfg["udid"] in devices():
            try:
                run("idevicepair", "-u", cfg["udid"], "validate")
            except RuntimeError:
                print("Mở khóa, chọn Tin cậy và xác nhận mật mã nếu iOS hỏi.")
                run("idevicepair", "-u", cfg["udid"], "pair")
        print(inspect_device(cfg))
        print("Kiểm tra Cài đặt → Nhà phát triển → Enable UI Automation và Tin cậy nhà phát triển.")
        if not current():
            print("Chỉ dùng tài khoản test riêng. Chạy kt-ios login nếu chưa đăng nhập.")
            result = sp.run([PLUME, "account", "devices", "--platform", "ios"],
                            env=dict(os.environ, RUST_LOG="info"), stdin=sp.DEVNULL,
                            stdout=sp.PIPE, stderr=sp.STDOUT, text=True, timeout=60)
            if result.returncode or "No accounts found" in result.stdout:
                raise RuntimeError("Kiểm tra Apple ID test bằng kt-ios login rồi chạy lại setup.")
            if cfg["udid"] not in result.stdout:
                run(PLUME, "account", "register-device", "-u", cfg["udid"], "-n", "KTM-QA-8Plus")
        sp.run(["systemctl", "--user", "enable", "--now", UNIT], check=True)
    elif action == "supervise":
        signal.signal(signal.SIGTERM, lambda *_: exit(0))
        supervise(cfg)
    elif action == "renew":
        save(FORCE, "renew")
        sp.run(["systemctl", "--user", "start", UNIT], check=True)
        print("Đã yêu cầu gia hạn. Xem kt-ios status.")
    elif action in ("status", "profile"):
        if action == "status":
            active = sp.run(["systemctl", "--user", "is-active", UNIT]).returncode == 0
            if active and STATE.exists():
                print(STATE.read_text())
            print("ready:", active and ready(cfg))
        print("Hạn UTC:", (current() or {}).get("expires", "chưa có"))
        if BLOCK.exists():
            print("Gia hạn:", BLOCK.read_text())
    elif action == "screenshot":
        if not ready(cfg):
            raise RuntimeError("WDA chưa sẵn sàng. Xem kt-ios status.")
        data = base64.b64decode(request(cfg, "screenshot"), validate=True)
        if not data.startswith(b"\x89PNG\r\n\x1a\n"):
            raise RuntimeError("Ảnh không hợp lệ.")
        with open(args.output, "xb") as dest:
            dest.write(data)
        print(args.output)


if __name__ == "__main__":
    try:
        main()
    except Exception as error:
        raise SystemExit(reason(error)) from None
