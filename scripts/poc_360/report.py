"""report.py <thư mục ra> <runs.jsonl> [<runs.jsonl> …] [--assets assets.csv]
Gộp số đo của device.py thành so-do.jsonl (đã lọc), CSV, bảng Markdown và biểu đồ PNG. Cần pillow.

Đọc được cả runs.jsonl gốc lẫn so-do.jsonl do chính script này ghi ra. Quy ước:
- Loại dòng `failed`, và dòng có `job` do app báo khác `job` được yêu cầu. Khi adb đứt, `logcat -c` không chạy và
  device.py đọc lại log của case trước; dòng đó trông như đo xong nhưng là số của case khác.
- Case có `pss_start` là lô đo PSS khi máy đã ổn định, không gộp vào bảng FPS.
- Dòng của supplement.py (`job` có `steps`) được nhận theo mã riêng của lượt. Nhóm "đo lại" bù vào case đã loại; hai nhóm
  "46 action", "100 nhân vật" cho PSS trước / đang giữ / sau khi bỏ gói và đỉnh RSS; nhóm "tải GPU" cho mức bận của GPU.
- PSS tụt dần qua các mẫu đầu (do thời gian hay do chính dumpsys thì chưa rõ), nên chỉ so các mẫu cùng thứ tự và cùng
  thời điểm. "Đo lại" chỉ có một mẫu, vì vậy không đưa PSS của nhóm này vào bảng có ba mẫu.
- Mỗi case lấy trung vị các cửa sổ đo; biến động = lớn nhất trừ nhỏ nhất.
- PSS lấy mẫu cuối của mỗi lần mở app, vì các mẫu đầu còn tụt. "Cao nhất" là mẫu lớn nhất, không phải đỉnh RAM thật.
- Tiết kiệm = (S − bản thử) / S. Thiếu S hoặc S = 0 thì N/A. Case thiếu ghi "không đo"."""

import argparse, csv, json
from pathlib import Path
from statistics import median
from PIL import Image, ImageDraw, ImageFont

VAR = ["S", "T", "Tx", "Txm", "A", "B", "Cx"]
NAME = {"S": "Baseline", "T": "Xếp chặt", "Tx": "Xếp chặt + ASTC", "Txm": "Xếp chặt + ASTC, vẽ lưới",
        "A": "A · rigid", "B": "B · mesh", "Cx": "C · lai + ASTC", "none": "Cảnh trống"}
CLIP = {"idle": "FreeNormalStand", "throw": "DartThrow", "mixed": "Trộn clip và hướng"}
COUNT = [1, 10, 50, 100, 200, 500]
MIB = 1024


def event(r, kind):
    return next((e for e in r["events"] if e["kind"] == kind), None)


def load(paths):
    """Trả về (case dùng được, dòng đã loại kèm lý do, dòng của supplement.py)."""
    good, out, chain = {}, [], []
    for path in paths:
        for line in open(path):
            try:
                r = json.loads(line)
            except ValueError:
                continue  # dòng cuối đang ghi dở
            if "steps" in r["job"]:
                codes = [e["ma"] for e in r["events"] if e["kind"] == "ready"]
                told = [{k: v for k, v in e["job"].items() if k != "ma"} for e in r["events"] if "job" in e]
                if r.get("failed") or told != r["job"]["steps"] or len({c.rsplit("-", 1)[0] for c in codes}) != 1:
                    out.append(dict(job=r["job"], when=r["when"], loai=r.get("failed") or "mã lượt hoặc cấu hình không khớp"))
                    continue
                chain.append(r)
                if r["job"]["ten"] == "đo lại":
                    j = r["job"]["steps"][0]
                    good[json.dumps(j, sort_keys=True)] = dict(r, job=j, do_lai=True)
                continue
            stale = next((e["job"] for e in r.get("events", []) if "job" in e and e["job"] != r["job"]), None)
            if r.get("loai"):
                out.append(r)
            elif r.get("failed"):
                out.append(dict(job=r["job"], when=r["when"], loai="mất kết nối giữa chừng, không có kết quả"))
            elif stale:
                out.append(dict(job=r["job"], when=r["when"], loai="đọc nhầm log cũ của case " + f"{stale['variant']} {stale['count']:g} {stale['clip']}"))
            else:
                good[json.dumps(r["job"], sort_keys=True)] = r
    for r in out:
        r["da_do_lai"] = json.dumps(r["job"], sort_keys=True) in good
    return list(good.values()), out, chain


def stat(v):
    v = [x for x in v if x is not None]
    return (median(v), max(v) - min(v)) if v else (None, None)


def memory(r):
    m = [x for x in r["mem"] if x.get("pss")]
    if not m:
        return {}
    last = m[-1]
    if r.get("do_lai"):  # một mẫu duy nhất, không so được với mẫu thứ ba của lượt chính
        return dict(gl=last["GL mtrack"] / MIB, pss=None, pss_cao_nhat=None)
    return dict(pss=last["pss"] / MIB, rss=last["rss"] / MIB, gl=(last.get("GL mtrack") or 0) / MIB,
                native=(last.get("Native Heap") or 0) / MIB, pss_cao_nhat=max(x["pss"] for x in m) / MIB)


def heat(r):
    a, b = r["before"], r["after"]
    return dict(luc=r["when"], pin_sau=b["battery"], muc_pin=b["level"], usb=b["usb"], thermal=max(a["thermal"] or 0, b["thermal"] or 0),
                ap_truoc=a["sensors"].get("AP"), ap_sau=b["sensors"].get("AP"), skin_sau=b["sensors"].get("SKIN"))


def bench_row(r):
    e, j = event(r, "bench"), r["job"]
    w = e["windows"]
    row = dict(bien_the=j["variant"], clip=j["clip"], so_nhan_vat=0 if j["variant"] == "none" else j["count"], cua_so=len(w), giay=j["seconds"], lam_nong=j["warm"])
    values = {"fps": [x["fps"] for x in w], "draw": [x["draws"] for x in w]}
    values.update({"frame_" + p: [x["frame"][p] for x in w] for p in ("p50", "p95", "p99")})
    values.update({"render_cpu": [x["render_cpu"]["mean"] for x in w], "script": [x["script"]["mean"] if "script" in x else None for x in w]})
    values["cpu"] = [x["render_cpu"]["mean"] + x["script"]["mean"] if "script" in x else None for x in w]
    gpu = [x["render_gpu"]["mean"] for x in w]
    values["render_gpu"] = gpu if any(gpu) else []
    for k, v in values.items():
        row[k], row[k + "_dao_dong"] = stat(v)
    L = e.get("load") or {}
    row.update(texture_that=(L.get("texture_bytes") or 0) / MIB**2, luoi_that=(L.get("mesh_bytes") or 0) / MIB**2)
    return {**row, **memory(r), **heat(r)}


def f(x, n=1):
    return "không đo" if x is None else f"{x:,.{n}f}".replace(",", " ").replace(".", ",").replace("-", "−")


def pm(x, spread, n=1):
    return f(x, n) + (f" ±{f(spread / 2, n)}" if x is not None and spread else "")


def save_pct(s, v):
    return None if not s or v is None else 100 * (s - v) / s


def pct(x):
    return "N/A" if x is None else f"{-x:+.0f}%".replace("+0%", "0%").replace("-0%", "0%").replace("-", "−")


def table(head, rows):
    return "\n".join(["| " + " | ".join(head) + " |", "|" + "|".join(["---"] + ["---:"] * (len(head) - 1)) + "|"] + ["| " + " | ".join(r) + " |" for r in rows]) + "\n"


def write(path, rows):
    if rows:
        with open(path, "w", newline="") as o:
            w = csv.DictWriter(o, list(dict.fromkeys(k for r in rows for k in r)), restval="N/A")
            w.writeheader()
            w.writerows({k: "N/A" if v is None else round(v, 4) if isinstance(v, float) else v for k, v in r.items()} for r in rows)


# Biểu đồ: nền trắng, khổ dọc cho điện thoại, vẽ gấp đôi rồi thu nhỏ
INK, SOFT, GRID, REST, PICK = "#191919", "#666666", "#e7e7e7", "#c2c2c2", "#00b894"
HUE = {"S": "#257de0", "T": "#f47230", "Tx": "#00b894", "Txm": "#f2a600"}
SHAPE = {"S": "tròn", "T": "vuông", "Tx": "thoi", "Txm": "tam giác"}
Z, WIDE = 2, 640


class Page:
    def __init__(self, height, title, note):
        self.size = (WIDE, height)
        self.im = Image.new("RGB", (WIDE * Z, height * Z), "#ffffff")
        self.g = ImageDraw.Draw(self.im)
        self.text(16, 14, title, 20, bold=True)
        for i, s in enumerate(note):
            self.text(16, 46 + 21 * i, s, 14, SOFT)
        self.top = 46 + 21 * len(note)

    def font(self, n, bold=False):
        return ImageFont.truetype(f"/usr/share/fonts/truetype/dejavu/DejaVuSans{'-Bold' if bold else ''}.ttf", n * Z)

    def text(self, x, y, s, n=15, c=INK, bold=False, a="la"):
        self.g.text((x * Z, y * Z), s, font=self.font(n, bold), fill=c, anchor=a)

    def wide(self, s, n=15):
        return self.g.textlength(s, font=self.font(n)) / Z

    def line(self, p, c, w=1):
        self.g.line([(x * Z, y * Z) for x, y in p], fill=c, width=round(w * Z), joint="curve")

    def mark(self, x, y, v):
        for r, c in ((7.5, "#ffffff"), (5, HUE[v])):
            box = {"tròn": None, "vuông": [(-.9, -.9), (.9, -.9), (.9, .9), (-.9, .9)], "thoi": [(0, -1.25), (1.25, 0), (0, 1.25), (-1.25, 0)], "tam giác": [(0, -1.2), (1.15, .9), (-1.15, .9)]}[SHAPE[v]]
            if box:
                self.g.polygon([((x + a * r) * Z, (y + b * r) * Z) for a, b in box], fill=c)
            else:
                self.g.ellipse([(x - r) * Z, (y - r) * Z, (x + r) * Z, (y + r) * Z], fill=c)

    def legend(self, y, series):
        x = 24
        for v in series:
            if x + 18 + self.wide(NAME[v], 14) > WIDE - 10:
                x, y = 24, y + 24
            self.mark(x, y, v)
            self.text(x + 14, y, NAME[v], 14, a="lm")
            x += 14 + self.wide(NAME[v], 14) + 28
        return y

    def save(self, path):
        self.im.resize(self.size, Image.LANCZOS).save(path, optimize=True)


def lines(path, title, note, panels, top, step, unit, guide=None, digits=1):
    """panels: [(tên, vị trí x, nhãn x, {bản: [y hoặc None]})]. Chỗ thiếu số thì ngắt đường, không nối qua."""
    ph, gap, left, right = 210, 74, 56, 124
    series = [v for v in HUE if any(v in s for *_, s in panels)]
    page = Page(46 + 21 * len(note) + 60 + len(panels) * (ph + gap), title, note)
    y0 = page.legend(page.top + 20, series) + 58
    for name, pos, labels, data in panels:
        page.text(left - 40, y0 - 30, name, 15, bold=True)
        X = lambda k: left + 14 + (pos[k] - pos[0]) / (pos[-1] - pos[0]) * (WIDE - left - right - 14)
        Y = lambda v: y0 + ph - v / top * ph
        for t in range(0, top + 1, step):
            page.line([(left, Y(t)), (WIDE - right + 8, Y(t))], REST if t == 0 else GRID)
            page.text(left - 8, Y(t), str(t), 14, SOFT, a="rm")
        if guide:
            for q in range(left, WIDE - right + 8, 10):
                page.line([(q, Y(guide[0])), (min(q + 6, WIDE - right + 8), Y(guide[0]))], SOFT, 1.5)
            page.text(left + 4, Y(guide[0]) + 5, guide[1], 13, SOFT)
        for k, l in enumerate(labels):
            page.text(X(k), y0 + ph + 8, str(l), 14, SOFT, a="ma")
        for v in series:
            run = []
            for k, y in enumerate(data.get(v, []) + [None]):
                if y is None:
                    if len(run) > 1:
                        page.line(run, HUE[v], 2)
                    run = []
                else:
                    run.append((X(k), Y(y)))
        for v in series:
            for k, y in enumerate(data.get(v, [])):
                if y is not None:
                    page.mark(X(k), Y(y), v)
        ends = sorted((Y(d[-1]), v, d[-1]) for v, d in data.items() if d and d[-1] is not None)
        if ends and all(b[0] - a[0] > 1 for a, b in zip(ends, ends[1:])) and max(e[2] for e in ends) - min(e[2] for e in ends) > top / 8:
            last = -99
            for y, v, value in ends:  # nhãn sát nhau thì đẩy xuống và kẻ đường dẫn
                at = max(y, last + 19)
                page.line([(X(len(labels) - 1) + 8, y), (X(len(labels) - 1) + 20, at)], REST)
                page.text(X(len(labels) - 1) + 24, at, f"{f(value, digits)} {unit}", 14, a="lm")
                last = at
        y0 += ph + gap
    page.save(path)


def bars(path, title, note, groups, unit):
    """groups: [(tên nhóm, [(nhãn, giá trị)])]. Bản được chọn tô màu, còn lại xám."""
    count = sum(len(rows) for _, rows in groups)
    page = Page(46 + 21 * len(note) + 24 + count * 34 + sum(44 if n else 8 for n, _ in groups), title, note)
    left = 24 + max(page.wide(l, 15) for _, rows in groups for l, _ in rows)
    top = max(v for _, rows in groups for _, v in rows)
    y = page.top + 14
    for name, rows in groups:
        if name:
            page.text(16, y + 4, name, 15, bold=True)
        y += 34 if name else 4
        for label, v in rows:
            x1 = left + 8 + v / top * (WIDE - left - 110)
            page.text(left, y + 14, label, 15, a="rm")
            c = PICK if label == NAME["Tx"] else REST
            page.g.rounded_rectangle([(left + 8) * Z, (y + 4) * Z, x1 * Z, (y + 24) * Z], radius=min(4, (x1 - left - 8) / 3) * Z, fill=c, corners=(False, True, True, False))
            page.text(x1 + 8, y + 14, f"{f(v, 0)} {unit}", 15, a="lm")
            y += 34
        y += 10
    page.save(path)


def main():
    p = argparse.ArgumentParser()
    p.add_argument("out", type=Path)
    p.add_argument("runs", nargs="+")
    p.add_argument("--assets", help="assets.csv do tools/poc-360/assets.py của repo Sketch ghi ra")
    a = p.parse_args()
    out = a.out
    out.mkdir(parents=True, exist_ok=True)
    runs, dropped, chain = load(a.runs)
    pick = lambda kind, settled=False: [r for r in runs if event(r, kind) and bool(r["job"].get("pss_start")) == settled]

    # Số đo gọn: giữ nguyên từng cửa sổ và từng mẫu bộ nhớ, bỏ event lặp; dòng đã loại chỉ còn lý do
    with open(out / "so-do.jsonl", "w") as o:
        for r in [r for r in runs if not r.get("do_lai")] + chain:
            events = [{k: v for k, v in e.items() if k not in ("fps", "frame")} for e in r["events"] if e["kind"] in ("device", "bench", "assets", "reload") or e["kind"] == "ready" and "ma" in e]
            extra = {"gpu": r["gpu"]} if r.get("gpu") else {}
            o.write(json.dumps({**{k: r[k] for k in ("job", "when", "before", "after", "mem")}, **extra, "events": events}, ensure_ascii=False, separators=(",", ":")) + "\n")
        for r in dropped:
            o.write(json.dumps(r, ensure_ascii=False, separators=(",", ":")) + "\n")

    # FPS, frame time, CPU theo số nhân vật
    B = [bench_row(r) for r in pick("bench")]
    at = {(r["bien_the"], r["clip"], r["so_nhan_vat"]): r for r in B}
    empty = next((r for r in B if r["bien_the"] == "none"), {})
    g = lambda v, c, n, k: at.get((v, c, n), {}).get(k)
    tang = lambda v, c, n: g(v, c, n, "pss") - empty["pss"] if empty.get("pss") and g(v, c, n, "pss") else None
    for r in B:
        for k in ("frame_p95", "cpu", "draw", "pss", "gl"):
            r["giam_" + k + "_pct"] = save_pct(g("S", r["clip"], r["so_nhan_vat"], k), r.get(k)) if r["bien_the"] not in ("S", "none") else None
    B.sort(key=lambda r: (list(CLIP).index(r["clip"]), r["so_nhan_vat"], (["none"] + VAR).index(r["bien_the"])))
    write(out / "bench.csv", B)

    # PSS khi máy đã ổn định
    E = {}
    for r in pick("bench", True):
        E.setdefault(r["job"]["variant"], []).append(bench_row(r))
    P = []
    for v in ["none"] + VAR:
        if v in E:
            row = dict(bien_the=v, so_lan_mo_app=len(E[v]))
            for k in ("pss", "pss_cao_nhat", "rss", "gl", "native", "frame_p95", "cpu"):
                row[k], row[k + "_dao_dong"] = stat([x[k] for x in E[v]])
            P.append(row)
    base = {r["bien_the"]: r for r in P}
    for r in P:
        r["pss_tang"] = r["pss"] - base["none"]["pss"] if "none" in base else None
        r["gl_tang"] = r["gl"] - base["none"]["gl"] if "none" in base else None
    for r in P:
        r["giam_pss_tang_pct"] = save_pct(base.get("S", {}).get("pss_tang"), r["pss_tang"]) if r["bien_the"] not in ("S", "none") else None
    write(out / "pss-on-dinh.csv", P)

    # Số bộ hình khác nhau được nạp
    group = {}
    for r in pick("assets"):
        group.setdefault((r["job"]["count"], VAR.index(r["job"]["variant"])), []).append(r)
    zero = {k: stat([memory(r)[k] for (n, _), v in group.items() if n == 0 for r in v])[0] for k in ("pss", "gl")}
    A = []
    for (n, v), items in sorted(group.items()):
        row = dict(bien_the=VAR[v], so_action=n, so_lan_mo_app=len(items), texture_that=event(items[0], "assets")["bytes"] / MIB**2)
        for k in ("pss", "gl"):
            row[k], row[k + "_dao_dong"] = stat([memory(r)[k] for r in items])
            row[k + "_tang"] = row[k] - zero[k]
        row["nap_ms"], row["nap_ms_dao_dong"] = stat([event(r, "assets")["load_ms"] for r in items])
        A.append(row)
    aa = {(r["bien_the"], r["so_action"]): r for r in A}
    for r in A:
        s = aa.get(("S", r["so_action"]), {})
        r["giam_pss_tang_pct"] = save_pct(s.get("pss_tang"), r["pss_tang"]) if r["bien_the"] != "S" else None
    write(out / "bo-hinh.csv", A)

    # Nạp lần đầu trong tiến trình mới, nạp lại, bỏ
    R = []
    for v in VAR:
        e = [event(r, "reload") for r in pick("reload") if r["job"]["variant"] == v]
        if e:
            row = dict(bien_the=v, so_lan_mo_app=len(e))
            row["dau_ms"], row["dau_ms_dao_dong"] = stat([x["runs"][0]["load_ms"] for x in e])
            row["lai_ms"], row["lai_ms_dao_dong"] = stat([y["load_ms"] for x in e for y in x["runs"][1:]])
            row.update(con_texture=max(x["left"]["texture"] for x in e), con_buffer=max(x["left"]["buffer"] for x in e))
            R.append(row)
    write(out / "nap.csv", R)

    # PSS trước khi nạp, đang giữ, sau khi bỏ gói; đỉnh RSS cộng dồn từ lúc mở app
    U = []
    for ten in ("100 nhân vật", "46 action"):
        for v in ("S", "T", "Tx"):
            m = [r["mem"] for r in chain if r["job"]["ten"] == ten and r["job"]["variant"] == v]
            if m:
                row = dict(nhom=ten, bien_the=v, so_lan_mo_app=len(m))
                for i, step in enumerate(("truoc", "dang_giu", "sau_khi_bo")):
                    for k, key in (("pss", "pss"), ("gl", "GL mtrack"), ("native", "Native Heap")):
                        row[f"{k}_{step}"], row[f"{k}_{step}_dao_dong"] = stat([x[i][key] / MIB for x in m])
                row["pss_con_lai"], row["pss_con_lai_dao_dong"] = stat([(x[2]["pss"] - x[0]["pss"]) / MIB for x in m])
                row["dinh_rss"], row["dinh_rss_dao_dong"] = stat([x[1]["hwm"] / MIB for x in m])
                row["dinh_rss_tang"] = stat([(x[1]["hwm"] - x[0]["hwm"]) / MIB for x in m])[0]
                U.append(row)
    for r in U:
        s = next((x for x in U if x["bien_the"] == "S" and x["nhom"] == r["nhom"]), {})
        r["giam_dinh_rss_pct"] = save_pct(s.get("dinh_rss"), r["dinh_rss"]) if r["bien_the"] != "S" else None
    write(out / "bo-goi.csv", U)

    # Tải GPU của cả máy khi vẽ 200 nhân vật; bỏ mẫu đọc ra xung 0
    G = []
    first = stat([r["mem"][0]["pss"] / MIB for r in chain if r["job"]["ten"] in ("100 nhân vật", "46 action")])[0]
    for v in VAR:
        L = [r for r in chain if r["job"]["ten"] == "tải GPU" and r["job"]["variant"] == v]
        if L:
            use = [[x for x in r["gpu"] if x[1]] for r in L]
            w = [event(r, "bench")["windows"][0] for r in L]
            row = dict(bien_the=v, so_lan_mo_app=len(L), so_mau=sum(map(len, use)), mau_xung_0=sum(len(r["gpu"]) for r in L) - sum(map(len, use)))
            row["xung_mhz"] = "–".join(str(q) for q in sorted({x[1] // 1000 for u in use for x in u}))
            for k, vals in (("ban_pct", [sum(x[0] for x in u) / len(u) for u in use]), ("ban_x_xung", [sum(x[0] * x[1] for x in u) / len(u) / 1e5 for u in use]),
                            ("frame_p95", [x["frame"]["p95"] for x in w]), ("fps", [x["fps"] for x in w]), ("cpu", [x["render_cpu"]["mean"] + x["script"]["mean"] for x in w]),
                            ("pss_mau_dau", [r["mem"][0]["pss"] / MIB for r in L]), ("dinh_rss", [r["mem"][0]["hwm"] / MIB for r in L])):
                row[k], row[k + "_dao_dong"] = stat(vals)
            row["pss_tang"] = row["pss_mau_dau"] - first if first else None
            G.append(row)
    s = next((x for x in G if x["bien_the"] == "S"), {})
    for r in G:
        for k in ("ban_x_xung", "frame_p95", "cpu", "pss_tang", "dinh_rss"):
            r[f"giam_{k}_pct"] = save_pct(s.get(k), r[k]) if r["bien_the"] != "S" else None
    write(out / "tai-gpu.csv", G)

    device = next((event(r, "device") for r in runs if event(r, "device")), {})
    still = [r for r in dropped if not r["da_do_lai"]]
    M = [f"# Số đo tablet\n\n{device.get('model')} · {device.get('gpu')} · Godot {device.get('godot')} · {len(runs)} case dùng được, {len(chain) - sum(bool(r.get('do_lai')) for r in runs)} lượt đo thêm, {len(dropped)} dòng đã loại.\n\n"
         "Phần trăm là thay đổi so với baseline, dấu trừ là giảm. ± là nửa khoảng cách giữa giá trị lớn nhất và nhỏ nhất.\n"]
    if still:
        M.append("## Case đã loại và chưa đo lại\n\n" + table(["Case", "Lý do"], [[f"{NAME[r['job']['variant']]} · {r['job'].get('count')} · {CLIP.get(r['job'].get('clip'))}", r["loai"]] for r in still]))
    shown = [v for v in VAR if any(r["bien_the"] == v for r in B)]
    for title, k, n, sign in (
        ("FPS", "fps", 1, True), ("Frame time p50, ms", "frame_p50", 2, True), ("Frame time p95, ms", "frame_p95", 2, True), ("Frame time p99, ms", "frame_p99", 2, True),
        ("CPU đo được mỗi khung: script + gọi vẽ, ms", "cpu", 2, True), ("Lệnh vẽ mỗi khung", "draw", 0, True),
        ("PSS lúc làm nóng, MiB (mẫu thứ ba)", "pss", 1, True), ("PSS cao nhất trong ba mẫu, MiB", "pss_cao_nhat", 1, True), ("GL mtrack, MiB", "gl", 1, True)):
        rows = []
        for c in CLIP:
            for q in COUNT:
                if any((v, c, q) in at for v in shown):
                    s = g("S", c, q, k)
                    rows.append([f"{CLIP[c]} · {q}"] + [pm(g(v, c, q, k), g(v, c, q, k + "_dao_dong"), n) + (f" ({pct(save_pct(s, g(v, c, q, k)))})" if sign and v != "S" and s and g(v, c, q, k) is not None else "") for v in shown])
        note = " Ba case đo lại chỉ có một mẫu PSS, lấy kiểu khác, nên bảng này ghi \"không đo\"." if k in ("pss", "pss_cao_nhat") and any(r.get("do_lai") for r in runs) else ""
        M.append(f"## {title}\n\nCảnh trống: {f(empty.get(k), n)}.{note}\n\n" + table(["Clip · số nhân vật"] + [NAME[v] for v in shown], rows))
    if P:
        M.append("## PSS khi máy đã ổn định, 100 nhân vật trộn clip\n\n" + table(["Bản", "Lần mở app", "PSS MiB", "Tăng so với cảnh trống", "Phần tăng so với baseline", "Mẫu cao nhất", "GL mtrack"],
            [[NAME[r["bien_the"]], str(r["so_lan_mo_app"]), pm(r["pss"], r["pss_dao_dong"]), f(r["pss_tang"]), pct(r["giam_pss_tang_pct"]) if r["bien_the"] not in ("S", "none") else "–", f(r["pss_cao_nhat"]), f(r["gl"])] for r in P]))
    if A:
        M.append(f"## Số bộ hình khác nhau được nạp, đủ 8 hướng\n\nPSS khi chưa nạp: {f(zero['pss'])} MiB.\n\n" + table(["Bản · số action", "Lần mở app", "Texture thật MiB", "PSS tăng MiB", "GL mtrack tăng MiB", "PSS tăng so với baseline", "Nạp ms"],
            [[f"{NAME[r['bien_the']]} · {r['so_action']}", str(r["so_lan_mo_app"]), f(r["texture_that"]), pm(r["pss_tang"], r["pss_dao_dong"]), f(r["gl_tang"]), pct(r["giam_pss_tang_pct"]) if r["bien_the"] != "S" else "–", pm(r["nap_ms"], r["nap_ms_dao_dong"], 0)] for r in A if r["so_action"]]))
    if R:
        M.append("## Nạp và bỏ gói, đủ 8 hướng, hai clip\n\n" + table(["Bản", "Lần đầu ms", "Nạp lại ms", "Texture còn sau khi bỏ", "Buffer còn sau khi bỏ"],
            [[NAME[r["bien_the"]], pm(r["dau_ms"], r["dau_ms_dao_dong"]), pm(r["lai_ms"], r["lai_ms_dao_dong"]), f"{r['con_texture']:.0f} byte", f"{r['con_buffer']:.0f} byte"] for r in R]))
    if U:
        M.append("## PSS trước khi nạp, đang giữ và sau khi bỏ gói\n\nMiB, mẫu ở giây 20 của mỗi bước, trung vị các lần mở app. Đỉnh RSS là VmHWM, cộng dồn từ lúc mở app.\n\n" + table(
            ["Nhóm · bản", "Lần mở app", "Trước", "Đang giữ", "Sau khi bỏ", "Còn lại so với trước", "Đỉnh RSS", "Đỉnh RSS so với baseline"],
            [[f"{r['nhom']} · {NAME[r['bien_the']]}", str(r["so_lan_mo_app"])] + [pm(r["pss_" + k], r[f"pss_{k}_dao_dong"]) for k in ("truoc", "dang_giu", "sau_khi_bo", "con_lai")]
             + [pm(r["dinh_rss"], r["dinh_rss_dao_dong"]), pct(r["giam_dinh_rss_pct"]) if r["bien_the"] != "S" else "–"] for r in U]))
    if G:
        M.append("## Tải GPU, 200 nhân vật trộn clip\n\nSố của cả máy, đọc mỗi giây trong 16 giây, trung vị các lần mở app. PSS là mẫu đầu ở giây 20.\n\n" + table(
            ["Bản", "Lần mở app", "GPU bận %", "Xung MHz", "Bận × xung so với baseline", "p95 ms", "CPU ms", "PSS tăng MiB", "Đỉnh RSS MiB"],
            [[NAME[r["bien_the"]], str(r["so_lan_mo_app"]), pm(r["ban_pct"], r["ban_pct_dao_dong"]), r["xung_mhz"], pct(r["giam_ban_x_xung_pct"]) if r["bien_the"] != "S" else "–",
              pm(r["frame_p95"], r["frame_p95_dao_dong"], 2), pm(r["cpu"], r["cpu_dao_dong"], 2), f(r["pss_tang"]), pm(r["dinh_rss"], r["dinh_rss_dao_dong"])] for r in G]))
    H = [heat(r) for r in runs + [r for r in chain if r["job"]["ten"] != "đo lại"]]
    span = lambda k: (lambda v: f"{f(min(v))}–{f(max(v))}" if v else "không đo")([float(x[k]) for x in H if x[k] is not None])
    M.append("## Nhiệt độ và nguồn\n\n" + table(["Mục", "Giá trị"], [["Từ – đến", f"{min(x['luc'] for x in H)} – {max(x['luc'] for x in H)}"], ["Pin °C", span("pin_sau")], ["Mức pin %", span("muc_pin")],
        ["Cắm USB", ", ".join(sorted({str(x["usb"]) for x in H}))], ["Cảm biến AP °C, sau case", span("ap_sau")], ["Cảm biến SKIN °C, sau case", span("skin_sau")], ["Trạng thái thermal cao nhất", str(max(x["thermal"] for x in H))]]))
    M.append("""## Không đo được

| Mục | Lý do |
|---|---|
| Thời gian GPU mỗi khung | Mali-G615 trả 0 cho bộ đếm của Godot. Tải GPU của cả máy thì đo được, xem bảng trên |
| FPS khi bỏ chặn 90 Hz | `build.sh` đặt `vsync_mode=0` nhưng máy vẫn báo `vsync: 1` |
| Đỉnh PSS | Chỉ có đỉnh RSS (VmHWM). Số này thấp hơn RSS của dumpsys nên chưa tính hết bộ nhớ đồ họa |
| CPU cả khung | Chỉ đo phần script và phần gọi vẽ của viewport |
| Nạp lạnh từ bộ nhớ máy | Tiến trình mới nhưng Android có thể còn giữ file trong cache |
""")
    (out / "bang.md").write_text("\n".join(M))

    N = [n for n in COUNT if any(r["so_nhan_vat"] == n for r in B)]
    def panels(value, order):
        for c in order:
            n = [q for q in N if any((v, c, q) in at for v in HUE)]
            if len(n) > 1:
                yield (CLIP[c], list(range(len(n))), n, {v: [value(v, c, q) for q in n] for v in HUE if any((v, c, q) in at for q in n)})
    order = ("mixed", "idle", "throw")
    if len(N) > 1:
        gap = "Chỗ ngắt: chỉ có số lấy mẫu kiểu khác." if any(r.get("do_lai") for r in runs) else ""
        miss = "Chỗ ngắt: không có số." if still else ""
        lines(out / "p95-theo-so-nhan-vat.png", "Frame time p95 theo số nhân vật", ["Đơn vị ms, thấp hơn là tốt hơn. Trục ngang: số nhân vật.", "Làm nóng 30 giây, trung vị 3 cửa sổ 60 giây. " + miss],
              list(panels(lambda v, c, q: g(v, c, q, "frame_p95"), order)), 20, 5, "ms", (1000 / 90, "một khung ở 90 Hz"))
        if empty.get("pss"):
            lines(out / "pss-theo-so-nhan-vat.png", "PSS tăng thêm theo số nhân vật", ["MiB so với cảnh trống. Mọi nhân vật dùng chung một bộ hình.", "Mẫu lấy lúc làm nóng, nhiễu khoảng ±6 MiB.", gap or miss],
                  list(panels(tang, order)), 30, 10, "MiB", digits=0)
    n = sorted({r["so_action"] for r in A})
    if len(n) > 1:
        top = 100 * int(max(r["pss_tang"] for r in A) // 100 + 1)
        lines(out / "pss-theo-so-bo-hinh.png", "PSS tăng thêm theo số action đã nạp", ["MiB so với khi chưa nạp. Mỗi action nạp đủ 8 hướng, Armor00.", "Trung vị 3 lần mở app, mẫu cuối."],
              [("Số action khác nhau", n, n, {v: [0 if q == 0 else aa[(v, q)]["pss_tang"] for q in n] for v in HUE if (v, n[-1]) in aa})], top, 100, "MiB", digits=0)
    if G:
        bars(out / "tai-gpu.png", "GPU bận bao nhiêu khi vẽ 200 nhân vật", ["% thời gian bận của cả máy, thấp hơn là tốt hơn.", f"Trộn clip, xung {G[0]['xung_mhz']} MHz ở mọi bản, trung vị 3 lần mở app."],
             [("", [(NAME[r["bien_the"]], r["ban_pct"]) for r in G])], "%")
    if a.assets:
        D = {r["bien_the"]: r for r in csv.DictReader(open(a.assets)) if r["pham_vi"] == "ca_hai"}
        show = [("S", NAME["S"]), ("T", NAME["T"]), ("Tx", NAME["Tx"]), ("Dx", "Dùng lại ảnh + ASTC"), ("Cx", "C · lai + ASTC *"), ("Bx", "B · mesh + ASTC *"), ("Ax", "A · rigid + ASTC *")]
        col = lambda k: [(l, int(D[v][k]) / 1024) for v, l in show]
        bars(out / "dung-luong-tai.png", "Dung lượng tải về", ["KiB, đủ 8 hướng, cả hai clip.", "* Không đạt hình ở DartThrow."], [("ZIP không nén, như production", col("tai_ve_zip_store")), ("ZIP có nén", col("tai_ve_zip_deflate"))], "KiB")
        bars(out / "texture.png", "Texture trong bộ nhớ", ["KiB pixel giao cho GPU, đủ 8 hướng, cả hai clip.", "* Không đạt hình ở DartThrow."], [("", col("texture"))], "KiB")
    print((out / "bang.md").read_text())


if __name__ == "__main__":
    main()
