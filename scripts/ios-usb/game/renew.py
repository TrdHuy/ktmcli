#!/usr/bin/env python3
"""Tự ký lại app game trên iPhone trước khi chữ ký Apple 7 ngày hết hạn.

renew.py           kiểm tra, chỉ gia hạn khi còn dưới 48 giờ
renew.py --force   gia hạn ngay
renew.py --install FILE  ký và cài bản game mới, dùng lại hồ sơ nếu còn trên 48 giờ
renew.py --status  xem hạn và kết quả gần nhất
Build và cài trọn gói: kt-ios-game.
"""
import datetime as dt, fcntl, importlib.machinery, importlib.util, json, os, shutil, subprocess, sys, tempfile, time
from pathlib import Path

D = Path(__file__).resolve().parent
# Bản cài đặt tên là kt-ios, bản trong repo là kt_ios.py.
TOOL = next(p for p in (D.parent / "kt-ios", D.parent / "kt_ios.py") if p.exists())
loader = importlib.machinery.SourceFileLoader("ktios", str(TOOL))
kt = importlib.util.module_from_spec(importlib.util.spec_from_loader("ktios", loader))
loader.exec_module(kt)
os.umask(0o077)
os.environ["PATH"] = str(kt.ROOT / "deps/usr/bin") + ":" + os.environ["PATH"]
cfg = {}
META, RESULT = D / "metadata.json", D / "result.json"
BUNDLE = "org.wayfarerlab.audit"
now = dt.datetime.now(dt.timezone.utc)


def load(path):
    return json.loads(path.read_text()) if path.exists() else {}


def finish(ok, message):
    kt.save(RESULT, json.dumps({"ok": ok, "at": now.isoformat(), "message": message}, ensure_ascii=False))
    print(message, flush=True)
    return 0 if ok else 1


def playing():
    try:
        return kt.request(cfg, "wda/activeAppInfo").get("bundleId") == cfg["bundle"]
    except (OSError, ValueError, AttributeError, KeyError):
        return False


def plume(*args):
    """Máy chủ anisette của công cụ ký hay lỗi tạm thời, trước khi tới Apple. Chỉ thử lại lỗi đó."""
    for attempt in range(6):
        result = subprocess.run([kt.PLUME, *map(str, args)], stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                                stderr=subprocess.STDOUT, text=True, errors="replace", timeout=300,
                                env=dict(os.environ, RUST_LOG="error"))
        if not result.returncode:
            return
        if "anisette" not in result.stdout:
            raise RuntimeError("Apple chưa cấp hồ sơ. " + kt.failure(result.stdout))
        print(f"Máy chủ xác minh lỗi, lần {attempt + 1}/6.", flush=True)
        if attempt < 5:
            time.sleep(60)
    raise RuntimeError("Máy chủ xác minh chưa hoạt động. Sẽ thử lại sau 1 giờ.")


def unblock_control_app():
    """kt-ios dừng hẳn sau một lần gia hạn lỗi. Yêu cầu nó thử lại, trừ khi cần đăng nhập."""
    meta = kt.current()
    if (meta and kt.BLOCK.exists() and kt.due(meta, 24, now) and "đăng nhập" not in kt.BLOCK.read_text()
            and cfg["udid"] in kt.devices()):
        kt.save(kt.FORCE, "renew")
        print("Đã yêu cầu gia hạn lại app điều khiển.")


def renew(old, source, reuse=False):
    with tempfile.TemporaryDirectory(dir=D) as name:
        folder = Path(name)
        temp, final = folder / "profile.ipa", folder / "signed.ipa"
        if reuse:
            meta = kt.profile(D / "signed.ipa", cfg, folder)
        else:
            plume("sign", "--apple-id", "--package", source, "--custom-identifier", cfg["bundle"], "--output", temp)
            meta = kt.profile(temp, cfg, folder)
        if old and meta["team"] != old["team"]:
            raise RuntimeError("Team ký đã thay đổi.")
        if not reuse and old and meta["expires"] <= old["expires"]:
            raise RuntimeError("Apple chưa cấp hạn mới. Giữ bản hiện tại.")
        key = Path.home() / ".config/PlumeImpactor/keys" / meta["team"] / "key.pem"
        kt.run(*kt.ios(cfg, "sign", "app", "--path=" + str(source), "--profile=" + str(folder / "profile"),
                       "--p12file=" + str(key), "--bundleid=" + cfg["bundle"], "--output=" + str(final)), timeout=300)
        if kt.profile(final, cfg, folder) != meta:
            raise RuntimeError("Profile thay đổi sau khi ký.")
        # Cài đè giữ nguyên dữ liệu app. Nếu cài lỗi, bản đang có trên máy vẫn còn.
        kt.run(*kt.ios(cfg, "install", "--path=" + str(final)), timeout=300)
        os.replace(final, D / "signed.ipa")
        kt.save(META, json.dumps(meta))
        return meta


def install(source, old):
    reuse = bool(old) and (D / "signed.ipa").exists() and not kt.due(old, 48, now)
    meta = renew(old, source, reuse)
    # Chỉ đổi bản nguồn khi đã cài xong, để lần tự gia hạn sau ký đúng bản đang chạy.
    pending = D / "source.ipa.new"
    shutil.copyfile(source, pending)
    os.replace(pending, D / "source.ipa")
    return meta


def main():
    old, last, force = load(META), load(RESULT), "--force" in sys.argv
    cfg.update(json.loads(kt.CONFIG.read_text()), bundle=BUNDLE)
    if "--status" in sys.argv:
        print("Hạn UTC:", old.get("expires", "chưa có"), "| Gần nhất:", last.get("message", "chưa chạy"))
        return 0
    with open(D / "lock", "w") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            print("Một lượt ký khác đang chạy. Chờ xong rồi thử lại.")
            return 1
        return work(old, last, force)


def work(old, last, force):
    if "--install" in sys.argv:
        source = Path(sys.argv[sys.argv.index("--install") + 1]).resolve(strict=True)
        try:
            kt.inspect_device(cfg)
            return finish(True, "Đã cài bản mới, hạn tới " + install(source, old)["expires"])
        except Exception as error:
            return finish(False, "Cài lỗi: " + kt.reason(error))
    if not force:
        unblock_control_app()
        if not (D / "source.ipa").exists():
            return 0
        if old and not kt.due(old, 48, now):
            return 0
        # Lỗi từ Apple thì chờ 6 giờ để không gọi liên tục. Lỗi máy chủ xác minh thì thử mỗi giờ.
        if last and not last["ok"] and "xác minh" not in last["message"] and now - dt.datetime.fromisoformat(last["at"]) < dt.timedelta(hours=6):
            return 0
        if cfg["udid"] not in kt.devices():
            print("Cần gia hạn nhưng chưa thấy iPhone qua USB. Sẽ thử lại sau 1 giờ.")
            return 0
        if playing() and old and not kt.due(old, 2, now):
            print("Game đang mở. Sẽ thử lại sau 1 giờ.")
            return 0
    try:
        kt.inspect_device(cfg)
        return finish(True, "Đã gia hạn tới " + renew(old, D / "source.ipa")["expires"])
    except Exception as error:
        return finish(False, "Gia hạn lỗi: " + kt.reason(error))


if __name__ == "__main__":
    sys.exit(main())
