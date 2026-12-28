"""device.py <tệp jobs.json> <thư mục ra> [--serial S]: chạy từng job trong một tiến trình app mới, thu KTMBENCH + PSS + nhiệt.
Ghi một dòng JSON mỗi case vào runs.jsonl; job đã có thì bỏ qua (chạy tiếp được)."""

import base64, json, os, re, subprocess, sys, time
from pathlib import Path

S = os.environ.get("ANDROID_SERIAL", "")
PK = "synclab.wayfarer.bench"
EX = f"/sdcard/Android/data/{PK}/files"


def sh(*a, t=30):
    return subprocess.run(["adb", "-s", S, "shell", *a], capture_output=True, text=True, timeout=t).stdout


def mem():
    o = sh("dumpsys", "meminfo", PK)
    g = lambda k: (lambda m: int(m[1]) if m else None)(re.search(rf"^\s*{k}:?\s+(\d+)", o, re.M))
    r = {
        k: g(k) for k in ("TOTAL PSS", "Native Heap", "Graphics", "GL mtrack", "EGL mtrack", "Private Other")
    }
    m = re.search(r"TOTAL PSS:\s+(\d+)\s+TOTAL RSS:\s+(\d+)", o)
    if m:
        r["pss"], r["rss"] = int(m[1]), int(m[2])
    return r


def state():
    b = sh("dumpsys", "battery")
    t = sh("dumpsys", "thermalservice")
    z = dict(re.findall(r"mValue=([\d.]+).*?mName=(\w+)", t))
    g = lambda k: (re.search(rf"^\s*{k}: (\S+)", b, re.M) or [0, None])[1]
    st = re.search(r"Thermal Status: (\d)", t)
    return dict(
        battery=int(g("temperature") or 0) / 10,
        level=g("level"),
        usb=g("USB powered"),
        thermal=int(st[1]) if st else None,
        sensors={v: float(k) for k, v in z.items()},
    )


def run(job):
    sh("am", "force-stop", PK)
    sh("logcat", "-c")
    text = "b64:" + base64.b64encode(json.dumps(job).encode()).decode()
    before = state()
    log = subprocess.Popen(
        ["adb", "-s", S, "logcat", "-v", "raw", "-s", "godot:V"], stdout=subprocess.PIPE, text=True
    )
    sh(f"mkdir -p {EX}; echo {text} > {EX}/case.txt")
    sh("am", "start", "-n", f"{PK}/com.godot.game.GodotAppLauncher")
    out, ms, err = [], [], []
    limit = (
        time.time()
        + job.get("warm", 0)
        + job.get("seconds", 0) * job.get("reps", 1)
        + job.get("hold", 0)
        + 90
    )
    ready = None
    import queue, threading

    q = queue.Queue()
    threading.Thread(target=lambda: [q.put(x) for x in log.stdout], daemon=True).start()
    nxt = None
    try:
        while time.time() < limit:
            try:
                l = q.get(timeout=0.3)
            except queue.Empty:
                l = None
            if l:
                if "KTMBENCH " in l:
                    r = json.loads(l.split("KTMBENCH ", 1)[1])
                    out.append(r)
                    if r["kind"] == "ready":
                        nxt = time.time() + min(5, job.get("warm", 5) * 0.6 if "warm" in job else 3)
                    if r["kind"] == "done":
                        break
                elif "ERROR" in l:
                    err.append(l.strip())
            if nxt and time.time() >= nxt and len(ms) < job.get("pss", 3):
                ms.append(mem())
                nxt = time.time() + job.get("gap", 8)
    finally:
        log.kill()
    sh("am", "force-stop", PK)
    return dict(
        job=job, events=out, mem=ms, before=before, after=state(), errors=err[:5], when=time.strftime("%F %T")
    )


if __name__ == "__main__":
    jobs = json.load(open(sys.argv[1]))
    O = Path(sys.argv[2])
    O.mkdir(parents=True, exist_ok=True)
    f = O / "runs.jsonl"
    seen = {json.dumps(json.loads(l)["job"], sort_keys=True) for l in open(f)} if f.exists() else set()
    sh("input", "keyevent", "KEYCODE_WAKEUP")
    sh("wm", "dismiss-keyguard")
    for i, j in enumerate(jobs):
        if json.dumps(j, sort_keys=True) in seen:
            continue
        while (state()["thermal"] or 0) >= 2:
            time.sleep(20)
        r = run(j)
        if not any(e["kind"] == "done" for e in r["events"]):
            r["failed"] = True
        open(f, "a").write(json.dumps(r) + "\n")
        b = next((e for e in r["events"] if e["kind"] in ("bench", "assets", "reload")), {})
        print(
            f"{i + 1}/{len(jobs)}",
            j,
            "fps",
            round(b.get("fps", 0), 1),
            "p95",
            b.get("frame", {}).get("p95"),
            "pss",
            [m.get("pss") for m in r["mem"]],
            "cpu",
            b.get("windows", [{}])[0].get("render_cpu", {}).get("p50"),
            "tex",
            b.get("after", b).get("texture"),
            "HỎNG" if r.get("failed") else "",
            flush=True,
        )
