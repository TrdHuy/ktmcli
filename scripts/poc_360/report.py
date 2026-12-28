"""report.py <runs.jsonl> <thư mục ra> [assets.json]: gộp số đo của device.py thành CSV, JSON, bảng Markdown và biểu đồ PNG.

Chạy được khi file đang ghi dở; case chưa có thì ghi N/A. Cần pillow. Quy ước:
- Mỗi case lấy trung vị của các cửa sổ đo, kèm biến động = lớn nhất trừ nhỏ nhất.
- PSS lấy trung vị các mẫu dumpsys trong một case; "cao nhất" là mẫu lớn nhất, không phải đỉnh RAM thật.
- Tiết kiệm = (S − bản thử) / S. S = 0 hoặc thiếu thì N/A."""

import csv, json, sys
from pathlib import Path
from statistics import median
from PIL import Image, ImageDraw, ImageFont

VAR = ["S", "T", "Tx", "Txm", "A", "B", "Cx"]
NAME = {"S": "Baseline", "T": "Xếp chặt", "Tx": "Xếp chặt + ASTC", "Txm": "Xếp chặt + ASTC, vẽ lưới",
        "A": "A · rigid", "B": "B · mesh", "Cx": "C · lai + ASTC", "none": "Cảnh trống"}
CLIP = {"idle": "FreeNormalStand", "throw": "DartThrow", "mixed": "Trộn clip và hướng"}
COUNT = [1, 10, 50, 100, 200, 500]
KIB = 1024


def load(path):
    """Dòng tốt cuối cùng của mỗi job, và số lần hỏng."""
    good, bad = {}, []
    for line in open(path):
        try:
            r = json.loads(line)
        except ValueError:
            continue  # dòng cuối đang ghi dở
        if r.get("failed"):
            bad.append(r)
        else:
            good[json.dumps(r["job"], sort_keys=True)] = r
    return list(good.values()), bad


def event(r, kind):
    return next((e for e in r["events"] if e["kind"] == kind), None)


def stat(v):
    v = [x for x in v if x is not None]
    return (median(v), max(v) - min(v)) if v else (None, None)


def memory(r):
    out = {}
    for key, k in (("pss", "pss"), ("rss", "rss"), ("gl", "GL mtrack"), ("native", "Native Heap")):
        v = [m.get(k) / KIB for m in r["mem"] if m.get(k)]
        out[key], out[key + "_dao_dong"] = stat(v)
    v = [m["pss"] / KIB for m in r["mem"] if m.get("pss")]
    out["pss_cao_nhat"] = max(v) if v else None
    return out


def heat(r):
    a, b = r["before"], r["after"]
    return dict(luc=r["when"], pin_truoc=a["battery"], pin_sau=b["battery"], muc_pin=b["level"], usb=b["usb"],
                thermal=max(a["thermal"] or 0, b["thermal"] or 0),
                ap_sau=b["sensors"].get("AP"), skin_sau=b["sensors"].get("SKIN"))


def bench_rows(runs):
    rows = []
    for r in runs:
        e = event(r, "bench")
        if not e:
            continue
        j = r["job"]
        w = e["windows"]
        row = dict(bien_the=j["variant"], clip=j["clip"], so_nhan_vat=0 if j["variant"] == "none" else j["count"],
                   cua_so=len(w), giay=j["seconds"], lam_nong=j["warm"])
        put = lambda k, v: row.update({k: stat(v)[0], k + "_dao_dong": stat(v)[1]})
        put("fps", [x["fps"] for x in w])
        for p in ("p50", "p95", "p99"):
            put("frame_" + p, [x["frame"][p] for x in w])
        for p in ("p50", "p95"):
            put("render_cpu_" + p, [x["render_cpu"][p] for x in w])
            put("script_" + p, [x["script"][p] if "script" in x else None for x in w])
        put("cpu", [x["render_cpu"]["mean"] + x["script"]["mean"] if "script" in x else None for x in w])
        gpu = [x["render_gpu"]["mean"] for x in w]
        put("render_gpu", gpu if any(gpu) else [])
        put("draw", [x["draws"] for x in w])
        L = e.get("load") or {}
        row.update(texture_that=(L.get("texture_bytes") or 0) / KIB**2, luoi_that=(L.get("mesh_bytes") or 0) / KIB**2,
                   nap_ms=L.get("load_ms"), hien_ms=L.get("visible_ms"))
        row.update(memory(r))
        row.update(heat(r))
        rows.append(row)
    key = lambda x: (list(CLIP).index(x["clip"]), x["so_nhan_vat"], (["none"] + VAR).index(x["bien_the"]))
    return sorted(rows, key=key)


def f(x, n=1):
    return "N/A" if x is None else f"{x:,.{n}f}".replace(",", " ").replace(".", ",").replace("-", "−")


def pm(x, spread, n=1):
    """Trung vị ± nửa khoảng dao động; chỉ một mẫu thì không ghi ±."""
    return f(x, n) + (f" ±{f(spread / 2, n)}" if x is not None and spread else "")


def save_pct(s, v):
    return None if not s or v is None else 100 * (s - v) / s


def pct(x):
    return "N/A" if x is None else f"{-x:+.0f}%".replace("+0%", "0%").replace("-0%", "0%").replace("-", "−")


def table(head, rows):
    out = ["| " + " | ".join(head) + " |", "|" + "|".join(["---"] + ["---:"] * (len(head) - 1)) + "|"]
    return "\n".join(out + ["| " + " | ".join(r) + " |" for r in rows]) + "\n"


def write(path, rows):
    if not rows:
        return
    keys = list(dict.fromkeys(k for r in rows for k in r))
    with open(path, "w", newline="") as o:
        w = csv.DictWriter(o, keys, restval="N/A")
        w.writeheader()
        w.writerows({k: "N/A" if v is None else round(v, 4) if isinstance(v, float) else v for k, v in r.items()} for r in rows)


# Biểu đồ đường, vẽ gấp đôi rồi thu nhỏ
INK, SOFT, GRID = "#191919", "#666666", "#e4e4e4"
HUE = {"S": "#257de0", "T": "#f47230", "Tx": "#00b894", "Txm": "#f2a600"}
Z = 2


def font(n, bold=False):
    return ImageFont.truetype(f"/usr/share/fonts/truetype/dejavu/DejaVuSans{'-Bold' if bold else ''}.ttf", n * Z)


def ticks(lo, hi):
    from math import floor, ceil, log10
    raw = (hi - lo) / 4 or 1
    m = 10 ** floor(log10(raw))
    step = next(s * m for s in (1, 2, 2.5, 5, 10) if s * m >= raw * 0.999)
    a = floor(lo / step) * step
    return [a + i * step for i in range(ceil((hi - a) / step - 1e-9) + 1)]


def chart(path, title, note, panels, unit, zero=False, base=None):
    """panels: [(tên, nhãn trục x, {biến thể: [y hoặc None]}, vị trí x hoặc None)]. Mọi khung chung một trục y."""
    ys = [y for _, _, s, _ in panels for v in s.values() for y in v if y is not None] + ([base] if base else [])
    if not ys:
        return False
    lo, hi = (0 if zero else min(ys)), max(ys)
    T = ticks(lo, hi if hi > lo else lo + 1)
    lo, hi = T[0], T[-1]
    pw, gap, left, top, ph = (330 if len(panels) > 1 else 620), 26, 62, 118, 280
    W = left + len(panels) * pw + (len(panels) - 1) * gap + (100 if len(panels) == 1 else 24)
    H = top + ph + 62
    im = Image.new("RGB", (W * Z, H * Z), "#ffffff")
    g = ImageDraw.Draw(im)
    text = lambda x, y, s, n=13, c=INK, b=False, a="la": g.text((x * Z, y * Z), s, font=font(n, b), fill=c, anchor=a)
    text(16, 12, title, 17, b=True)
    text(16, 38, note, 12, SOFT)
    x = 16
    for v in HUE:
        if any(v in s for _, _, s, _ in panels):
            g.line([(x * Z, 74 * Z), ((x + 22) * Z, 74 * Z)], fill=HUE[v], width=3 * Z)
            text(x + 28, 74, NAME[v], 13, a="lm")
            x += 28 + g.textlength(NAME[v], font=font(13)) / Z + 24
    Y = lambda y: top + ph - (y - lo) / (hi - lo) * ph
    for i, (name, labels, series, pos) in enumerate(panels):
        x0 = left + i * (pw + gap)
        text(x0, top - 24, name, 13, b=True)
        for t in T:
            g.line([(x0 * Z, Y(t) * Z), ((x0 + pw) * Z, Y(t) * Z)], fill=GRID, width=Z)
            if i == 0:
                text(x0 - 8, Y(t), f"{t:g}".replace(".", ","), 12, SOFT, a="rm")
        pos = pos or list(range(len(labels)))
        X = lambda k: x0 + 18 + (pos[k] - pos[0]) / (pos[-1] - pos[0]) * (pw - 36)
        for k, l in enumerate(labels):
            text(X(k), top + ph + 8, str(l), 12, SOFT, a="ma")
        if base is not None:
            for q in range(x0, x0 + pw, 10):
                g.line([(q * Z, Y(base) * Z), (min(q + 6, x0 + pw) * Z, Y(base) * Z)], fill=SOFT, width=Z)
            text(x0 + pw, Y(base) - 16, f"Cảnh trống {f(base, 0)}", 11, SOFT, a="ra")
        ends = []
        for v, y in series.items():
            p = [(X(k) * Z, Y(q) * Z) for k, q in enumerate(y) if q is not None]
            if len(p) > 1:
                g.line(p, fill=HUE[v], width=2 * Z, joint="curve")
            for a, b in p:
                for r, c in ((6, "#ffffff"), (4, HUE[v])):
                    g.ellipse((a - r * Z, b - r * Z, a + r * Z, b + r * Z), fill=c)
            if len(panels) == 1 and p and y[-1] is not None and all(abs(p[-1][1] / Z - q) > 14 for q in ends):
                ends.append(p[-1][1] / Z)
                text(p[-1][0] / Z + 10, p[-1][1] / Z, f(y[-1], 0 if y[-1] >= 10 else 1) + " " + unit, 12, a="lm")
    im.resize((W, H), Image.LANCZOS).save(path, optimize=True)
    return True


def main(src, out, asset=None):
    out = Path(out)
    out.mkdir(parents=True, exist_ok=True)
    runs, bad = load(src)
    B = bench_rows(runs)
    at = {(r["bien_the"], r["clip"], r["so_nhan_vat"]): r for r in B}
    empty = next((r for r in B if r["bien_the"] == "none"), None)
    g = lambda v, c, n, k: (at.get((v, c, n)) or {}).get(k)
    for r in B:
        s = at.get(("S", r["clip"], r["so_nhan_vat"]))
        for k in ("pss", "gl", "frame_p95", "cpu", "render_cpu_p50", "script_p50", "draw"):
            r["giam_" + k + "_pct"] = save_pct((s or {}).get(k), r[k]) if r["bien_the"] not in ("S", "none") else None
        for k in ("pss", "gl", "rss"):
            r[k + "_tren_canh_trong"] = r[k] - empty[k] if empty and r[k] is not None and empty[k] is not None else None
    write(out / "bench.csv", B)
    win = []
    for r in runs:
        e = event(r, "bench")
        for i, w in enumerate(e["windows"] if e else []):
            row = dict(bien_the=r["job"]["variant"], clip=r["job"]["clip"], so_nhan_vat=r["job"]["count"], cua_so=i + 1, fps=w["fps"], draw=w["draws"])
            row.update({f"{a}_{b}": x for a in ("frame", "render_cpu", "script") for b, x in w.get(a, {}).items()})
            win.append(row)
    write(out / "cua-so.csv", win)

    # Trục số asset khác nhau
    group = {}
    for r in runs:
        e = event(r, "assets")
        if e:
            group.setdefault((r["job"]["variant"], r["job"]["count"]), []).append((r, e))
    none = [memory(r) for k, v in group.items() if k[1] == 0 for r, _ in v]
    zero = {k: stat([m[k] for m in none])[0] for k in ("pss", "gl")}
    A = []
    for (v, n), items in sorted(group.items(), key=lambda x: (x[0][1], VAR.index(x[0][0]))):
        m = [memory(r) for r, _ in items]
        row = dict(bien_the=v, so_action=n, so_lan=len(items), texture_that=items[0][1]["bytes"] / KIB**2)
        for k in ("pss", "gl"):
            row[k], row[k + "_dao_dong"] = stat([x[k] for x in m])
            row[k + "_tang"] = row[k] - zero[k] if zero[k] is not None and row[k] is not None else None
        row["nap_ms"], row["nap_ms_dao_dong"] = stat([e["load_ms"] for _, e in items])
        A.append(row)
    write(out / "asset-khac-nhau.csv", A)
    aa = {(r["bien_the"], r["so_action"]): r for r in A}

    # Nạp lần đầu trong tiến trình mới, nạp lại, bỏ
    G = {}
    for r in runs:
        e = event(r, "reload")
        if e:
            G.setdefault(r["job"]["variant"], []).append(e)
    R = []
    for v in VAR:
        if v in G:
            first = [e["runs"][0] for e in G[v]]
            again = [x for e in G[v] for x in e["runs"][1:]]
            row = dict(bien_the=v, so_tien_trinh=len(G[v]))
            for k in ("load_ms", "visible_ms"):
                row["dau_" + k], row["dau_" + k + "_dao_dong"] = stat([x[k] for x in first])
                row["lai_" + k], row["lai_" + k + "_dao_dong"] = stat([x[k] for x in again])
            row["con_texture"] = max(e["left"]["texture"] for e in G[v])
            row["con_buffer"] = max(e["left"]["buffer"] for e in G[v])
            R.append(row)
    write(out / "nap.csv", R)

    # JSON thô đã gọn: bỏ log lỗi và cấu hình lặp, giữ đủ từng cửa sổ và từng mẫu bộ nhớ
    slim = [dict(job=r["job"], mem=r["mem"], before=r["before"], after=r["after"], when=r["when"], failed=bool(r.get("failed")),
                 so_loi=len(r.get("errors") or []),
                 events=[{k: x for k, x in e.items() if k not in ("job", "fps", "frame")} for e in r["events"] if e["kind"] in ("bench", "assets", "reload")])
            for r in runs + bad]
    device = next((event(r, "device") for r in runs if event(r, "device")), {})
    (out / "raw.json").write_text(json.dumps(dict(device=device, runs=slim), ensure_ascii=False, separators=(",", ":")))

    # Bảng Markdown
    M = [f"# Số đo tablet\n\n{device.get('model')} · {device.get('gpu')} · Godot {device.get('godot')} · {len(runs)} case xong, {len(bad)} lần hỏng đã loại.\n\nTrong ngoặc là thay đổi so với baseline, dấu trừ là giảm. ± là nửa khoảng cách giữa mẫu lớn nhất và nhỏ nhất.\n"]
    vs = [v for v in VAR if any(r["bien_the"] == v for r in B)]
    for title, k, n, sign in (
        ("PSS, MiB (trung vị các mẫu)", "pss", 0, True), ("PSS cao nhất trong các mẫu, MiB", "pss_cao_nhat", 0, False),
        ("Bộ nhớ GPU của tiến trình (GL mtrack), MiB", "gl", 1, True), ("FPS", "fps", 1, False),
        ("Frame time p50, ms", "frame_p50", 2, False), ("Frame time p95, ms", "frame_p95", 2, True), ("Frame time p99, ms", "frame_p99", 2, False),
        ("CPU mỗi khung: script + gọi vẽ, ms (trung bình)", "cpu", 2, True), ("Lệnh vẽ mỗi khung", "draw", 0, True)):
        rows = []
        for c in CLIP:
            for q in COUNT:
                if not any((v, c, q) in at for v in vs):
                    continue
                s = g("S", c, q, k)
                rows.append([f"{CLIP[c]} · {q}"] + [
                    pm(g(v, c, q, k), g(v, c, q, k + "_dao_dong"), n)
                    + (f" ({pct(save_pct(s, g(v, c, q, k)))})" if sign and v != "S" and s and g(v, c, q, k) is not None else "") for v in vs])
        note = f"Cảnh trống: {f(empty[k], n)}.\n\n" if empty and empty.get(k) is not None else ""
        M.append(f"## {title}\n\n{note}" + table(["Clip · số nhân vật"] + [NAME[v] for v in vs], rows))
    if A:
        M.append(f"## Số action khác nhau được nạp, đủ 8 hướng\n\nPSS khi chưa nạp: {f(zero['pss'], 0)} MiB.\n\n" + table(
            ["Bản · số action", "Lần đo", "Texture thật MiB", "PSS tăng MiB", "GL mtrack tăng MiB", "PSS tăng so với baseline", "Nạp ms"],
            [[f"{NAME[r['bien_the']]} · {r['so_action']}", str(r["so_lan"]), f(r["texture_that"]), pm(r["pss_tang"], r["pss_dao_dong"]), f(r["gl_tang"]),
              pct(save_pct((aa.get(("S", r["so_action"])) or {}).get("pss_tang"), r["pss_tang"])) if r["bien_the"] != "S" else "–", f(r["nap_ms"], 0)] for r in A if r["so_action"]]))
    if R:
        M.append("## Nạp và bỏ gói (đủ 8 hướng, hai clip)\n\n" + table(
            ["Bản", "Lần đầu ms", "Nạp lại ms", "Texture còn sau khi bỏ", "Buffer còn sau khi bỏ"],
            [[NAME[r["bien_the"]], pm(r["dau_load_ms"], r["dau_load_ms_dao_dong"]), pm(r["lai_load_ms"], r["lai_load_ms_dao_dong"]),
              f"{r['con_texture']:.0f} byte", f"{r['con_buffer']:.0f} byte"] for r in R]))
    H = [heat(r) for r in runs]
    if H:
        span = lambda k: (lambda v: f"{f(min(v))}–{f(max(v))}" if v else "N/A")([float(x[k]) for x in H if x[k] is not None])
        M.append("## Nhiệt độ và nguồn\n\n" + table(["Mục", "Giá trị"], [
            ["Từ – đến", f"{min(x['luc'] for x in H)} – {max(x['luc'] for x in H)}"], ["Pin °C", span("pin_sau")], ["Mức pin %", span("muc_pin")],
            ["Cắm USB", ", ".join(sorted({str(x["usb"]) for x in H}))], ["Cảm biến AP °C", span("ap_sau")], ["Cảm biến SKIN °C", span("skin_sau")],
            ["Trạng thái thermal cao nhất", str(max(x["thermal"] for x in H))]]))
    M.append("""## Không đo được

| Mục | Lý do |
|---|---|
| Thời gian GPU | Mali-G615 trả 0 cho bộ đếm của Godot |
| Đỉnh RAM thật | Chỉ lấy mẫu PSS vài lần mỗi case; số "cao nhất" là mẫu lớn nhất |
| Thời gian CPU cả khung | Chỉ đo phần script và phần gọi vẽ của viewport |
| Nạp lạnh từ bộ nhớ máy | Tiến trình mới nhưng Android có thể còn giữ file trong cache; không có quyền xóa cache |
""")
    (out / "bao-cao.md").write_text("\n".join(M))
    (out / "bao-cao.json").write_text(json.dumps(dict(device=device, bench=B, asset=A, nap=R, canh_trong=empty), ensure_ascii=False, indent=1))

    # Biểu đồ
    N = [n for n in COUNT if any(r["so_nhan_vat"] == n for r in B)]
    pick = lambda k, c: {v: [g(v, c, n, k) for n in N] for v in HUE if any(g(v, c, n, k) is not None for n in N)}
    seen = [c for c in CLIP if pick("fps", c)]
    if len(N) > 1:
        chart(out / "pss.png", "PSS theo số nhân vật", "MiB, trục không bắt đầu từ 0. Trục ngang: số nhân vật, các mức cách đều nhau.",
              [(CLIP[c], N, pick("pss", c), None) for c in seen], "MiB", base=empty and empty["pss"])
        chart(out / "frame-p95.png", "Frame time p95 theo số nhân vật", "ms, càng thấp càng tốt. Màn hình 90 Hz giữ mỗi khung ở khoảng 11 ms trở lên. Trục ngang: số nhân vật.",
              [(CLIP[c], N, pick("frame_p95", c), None) for c in seen], "ms", zero=True)
        chart(out / "cpu.png", "CPU mỗi khung: script + gọi vẽ", "ms, càng thấp càng tốt. Số này không bị màn hình 90 Hz chặn. Trục ngang: số nhân vật.",
              [(CLIP[c], N, pick("cpu", c), None) for c in seen], "ms", zero=True)
    n = sorted({r["so_action"] for r in A})
    if len(n) > 1:
        chart(out / "pss-asset.png", "PSS tăng thêm theo số action được nạp", "MiB so với khi chưa nạp. Mỗi action nạp đủ 8 hướng, Armor00.",
              [("", n, {v: [0 if q == 0 else (aa.get((v, q)) or {}).get("pss_tang") for q in n] for v in HUE if any((v, q) in aa for q in n if q)}, n)], "MiB", zero=True)
    print((out / "bao-cao.md").read_text())


if __name__ == "__main__":
    main(*sys.argv[1:])
