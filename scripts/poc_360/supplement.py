"""supplement.py <jobs.json> <thư mục ra>: đo bù cho #360, dùng lại device.py.

1. Đo lại các case trong jobs.json và chỉ nhận kết quả khi app báo đúng mã của lượt đang chạy. Lần đo chính từng đọc
   nhầm log của case trước khi adb đứt đúng lúc xóa log.
2. PSS trước khi nạp, khi đang giữ và sau khi bỏ gói, cùng đỉnh RSS (VmHWM) của tiến trình.
3. Tải GPU: phần trăm bận × xung, đọc từ /sys/kernel/gpu mỗi giây trong lúc vẽ 200 nhân vật.
"""
import base64, json, queue, random, re, subprocess, sys, threading, time
from pathlib import Path

import device

HOLD = 26
empty = lambda: dict(mode="assets", variant="S", count=0, hold=HOLD)


def sequences():
    jobs = []
    for lan in (1, 2, 3):
        turn = [(v, k) for v in ("S", "T", "Tx") for k in ("46 action", "100 nhân vật")]
        random.Random(360 + lan).shuffle(turn)
        for v, k in turn:
            held = (dict(mode="assets", variant=v, count=46, hold=HOLD) if k == "46 action" else
                    dict(mode="bench", variant=v, count=100, clip="mixed", warm=HOLD, seconds=5, reps=1, seed=360))
            jobs.append(dict(ten=k, variant=v, lan=lan, steps=[empty(), held, empty()]))
        turn = ["S", "T", "Tx", "Txm"]
        random.Random(720 + lan).shuffle(turn)
        for v in turn:
            jobs.append(dict(ten="tải GPU", variant=v, lan=lan, steps=[
                dict(mode="bench", variant=v, count=200, clip="mixed", warm=25, seconds=20, reps=1, seed=360)]))
    return jobs


def gpu(seconds):
    """[bận %, xung kHz] mỗi giây, bằng một lệnh adb duy nhất để không làm phiền máy."""
    text = device.sh(f"for i in $(seq {seconds}); do echo $(cat /sys/kernel/gpu/gpu_busy /sys/kernel/gpu/gpu_clock); sleep 1; done", t=seconds + 30)
    return [[int(x) for x in re.findall(r"\d+", l)] for l in text.splitlines() if l.strip()]


def peak():
    pid = device.sh("pidof", device.PK).strip()
    m = re.search(r"VmHWM:\s+(\d+)", device.sh("cat", f"/proc/{pid}/status")) if pid else None
    return int(m[1]) if m else None


def run(steps, code, load=False):
    """Một lần mở app chạy các bước nối nhau. Lấy PSS ở giây 20 của mỗi bước."""
    sh = device.sh
    sh("am", "force-stop", device.PK)
    sh("logcat", "-c")
    text = ";".join(json.dumps(dict(s, ma=f"{code}-{i}")) for i, s in enumerate(steps))
    text = "b64:" + base64.b64encode(text.encode()).decode()
    log = subprocess.Popen(["adb", "-s", device.S, "logcat", "-v", "raw", "-s", "godot:V"], stdout=subprocess.PIPE, text=True)
    lines = queue.Queue()
    threading.Thread(target=lambda: [lines.put(x) for x in log.stdout], daemon=True).start()
    sh(f"mkdir -p {device.EX}; echo {text} > {device.EX}/case.txt")
    sh("am", "start", "-n", f"{device.PK}/com.godot.game.GodotAppLauncher")
    out, mem, part, due, busy = [], [], "", None, []
    end = time.time() + 120 + sum(s.get("hold", 0) + s.get("warm", 0) + s.get("seconds", 0) * s.get("reps", 1) for s in steps)
    try:
        while time.time() < end:
            try:
                l = lines.get(timeout=0.3)
            except queue.Empty:
                l = ""
                if log.poll() is not None:
                    break
            if "KTMBENCH# " in l:
                part += l.split("KTMBENCH# ", 1)[1].rstrip("\r\n")
            elif "KTMBENCH " in l:
                r, part = json.loads(part + l.split("KTMBENCH ", 1)[1].rstrip("\r\n")), ""
                out.append(r)
                if r["kind"] == "ready":
                    due = time.time() + 20
                if r["kind"] == "done":
                    break
            if due and time.time() >= due:
                due = None
                if load:
                    time.sleep(6)  # vào cửa sổ đo, sau 25 giây làm nóng
                    busy = gpu(16)
                mem.append(dict(device.mem(), hwm=peak()))
    finally:
        log.kill()
    sh("am", "force-stop", device.PK)
    codes = [r.get("ma") for r in out if r["kind"] == "ready"]
    bad = "" if codes == [f"{code}-{i}" for i in range(len(steps))] else f"mã {codes} không khớp"
    if not bad and out[-1]["kind"] != "done":
        bad = "chưa chạy hết"
    if not bad and (len(mem) != len(steps) or any(not m.get("pss") for m in mem)):
        bad = "thiếu số PSS"
    if not bad and load and len(busy) < 12:
        bad = "thiếu số GPU"
    return dict(events=out, mem=mem, gpu=busy, failed=bad)


def main():
    out = Path(sys.argv[2])
    out.mkdir(parents=True, exist_ok=True)
    f = out / "runs.jsonl"
    jobs = [dict(ten="đo lại", lan=1, steps=[j]) for j in json.load(open(sys.argv[1]))] + sequences()
    key = lambda j: json.dumps(j, sort_keys=True)
    seen = {key(r["job"]) for r in map(json.loads, f.open()) if not r["failed"]} if f.exists() else set()
    for attempt in range(4):
        for i, j in enumerate(jobs, 1):
            if key(j) in seen:
                continue
            device.online()
            while device.busy():
                print("máy đang được dùng, chờ", flush=True)
                time.sleep(60)
            device.sh("input", "keyevent", "KEYCODE_WAKEUP")
            device.sh("wm", "dismiss-keyguard")
            try:
                before = device.state()
                r = dict(run(j["steps"], f"{int(time.time())}", j["ten"] == "tải GPU"), job=j, before=before, after=device.state(), when=time.strftime("%F %T"))
            except (subprocess.TimeoutExpired, ValueError) as e:
                print("lỗi", e, flush=True)
                time.sleep(20)
                continue
            if not r["failed"]:
                seen.add(key(j))
            with f.open("a") as o:
                o.write(json.dumps(r, ensure_ascii=False) + "\n")
            print(f"{i}/{len(jobs)}", j["ten"], j.get("variant", j["steps"][0]["variant"]), "lần", j["lan"],
                  "fps", [round(w["fps"], 1) for e in r["events"] if e["kind"] == "bench" for w in e["windows"]],
                  "pss", [m.get("pss") for m in r["mem"]], "đỉnh", [m.get("hwm") for m in r["mem"]], "gpu", r["gpu"][:3],
                  "HỎNG: " + r["failed"] if r["failed"] else "", flush=True)
    device.sh("input", "keyevent", "KEYCODE_SLEEP")
    left = sum(key(j) not in seen for j in jobs)
    print(f"CÒN {left} case" if left else "XONG", flush=True)
    return bool(left)


if __name__ == "__main__":
    sys.exit(main())
