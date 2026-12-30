"""Watch a synthetic bot in Chromium: a loopback WebSocket plays the dashboard records (#228, #237).

Also takes the bot over and hands it back on the same page (KiemTheMobile#295)."""
import argparse
import asyncio
from functools import partial
from http.server import ThreadingHTTPServer
import json
import os
from pathlib import Path
import re
import struct
import tempfile
import threading
import time
from urllib.parse import urlsplit

from playwright.sync_api import sync_playwright
import websockets

from export_web import export
from test_web_game import Site, files, local_server

HERE = Path(__file__).resolve().parent
BOT = 200108
TICKET = "qa-ticket_01"
SERVER, BOT_FRAME, LIVE, END, CONTROL = range(5)
HELLO, TAKE, PACKET, RETURN = range(16, 20)
CONTROL_TICKET = "ve-dieu-khien-web"
SNAPSHOT_FRAMES = 150000


def varint(value):
    out = bytearray()
    while True:
        part, value = value & 0x7F, value >> 7
        out.append(part | (0x80 if value else 0))
        if not value:
            return bytes(out)


def message(fields):
    out = bytearray()
    for key, value in fields.items():
        if isinstance(value, str):
            data = value.encode()
            out += varint(key << 3 | 2) + varint(len(data)) + data
        else:
            out += varint(key << 3) + varint(value)
    return bytes(out)


def frame(command, body):
    return struct.pack("<IH", len(body) + 2, command) + body


def record(kind, content=b""):
    return struct.pack("<BI", kind, len(content)) + content


def fixture():
    rows = [json.loads(line) for line in (HERE / "reference/spectator-wire.jsonl").read_text().splitlines()]
    return [record(BOT_FRAME if row["kind"] == "C" else SERVER, frame(row["cmd"], bytes.fromhex(row["hex"])))
            for row in rows]


def role(map_id, x, y):
    return message({1: BOT, 2: "QA-Bot", 4: 1, 5: 12, 12: map_id, 13: x, 14: y, 15: 2,
                    16: 200, 17: 250, 18: 50, 19: 60, 20: 30, 21: 40, 50: 20})


def stream():
    """Snapshot, live map change and fights, the bot's walk and stop, a new session on map 6, then the end."""
    # A bot idle for hours: 150 000 snapshot frames, mostly 166 and the 112 it
    # sent up, before the last position and the live marker.
    lives = [record(SERVER, frame(166, message({1: BOT, 2: hp, 3: 50, 4: 30, 5: 250, 6: 60, 7: 40})))
             for hp in (199, 200)]
    filler = bytearray()
    for i in range(SNAPSHOT_FRAMES):
        if i % 10 == 9:
            filler += record(BOT_FRAME, frame(112, message({1: BOT, 2: 6, 3: 7000 + i % 977, 4: 3000 + i % 613})))
        else:
            filler += lives[i % 2]
    snapshot = (record(SERVER, frame(104, role(6, 7800, 3400))) + record(SERVER, frame(105, b"%d:1" % BOT)) +
                bytes(filler) + record(BOT_FRAME, frame(112, message({1: BOT, 2: 6, 3: 7810, 4: 3390}))) +
                record(LIVE))
    rows = fixture()
    # The fixture order: 123 to map 35, monsters and fights, a 183, then 107, 166 x2 and 413.
    walk = rows.index(next(r for r in rows if r[9:11] == struct.pack("<H", 107)))
    fights = b"".join(rows[:walk])
    fights += record(SERVER, frame(183, str(BOT).encode()))
    fights += record(SERVER, frame(119, message({1: BOT, 2: 960, 3: 910, 4: 5, 6: 180, 7: 50, 8: 30})))
    moves = b"".join(rows[walk:-1])
    stop = rows[-1]
    # After a quiet gap the hub sends the bot's new 104 on the same stream.
    rejoin = record(SERVER, frame(104, role(6, 7700, 3300))) + record(
        SERVER, frame(166, message({1: BOT, 2: 180, 3: 100, 4: 500, 5: 200, 6: 100, 7: 500})))
    return [snapshot, fights, moves, stop, rejoin, record(END, "bot đã dừng".encode())]


class Dashboard:
    def __init__(self, batches):
        self.batches = batches
        self.sent = threading.Semaphore(0)
        self.release = asyncio.Event()
        self.requests, self.protocols, self.received = [], [], 0
        self.loop = asyncio.new_event_loop()
        self.ready = threading.Event()
        self.connected = threading.Event()
        self.sent_at = []

    async def handle(self, socket):
        self.requests.append(socket.request.path)
        self.protocols.append(socket.request.headers.get("Sec-WebSocket-Protocol", ""))
        reader = asyncio.ensure_future(self.drain(socket))
        self.connected.set()
        for batch in self.batches:
            await self.release.wait()
            self.release.clear()
            # The dashboard forwards TCP reads of up to 64 KiB, so records cross messages.
            self.sent_at.append(time.monotonic())
            for offset in range(0, len(batch), 65536):
                await socket.send(batch[offset:offset + 65536])
            self.sent.release()
        await asyncio.sleep(1.5)
        reader.cancel()

    async def drain(self, socket):
        async for data in socket:
            self.received += len(data)

    def next(self, page):
        self.loop.call_soon_threadsafe(self.release.set)
        # Playwright routes only run while the page is waited on.
        for _ in range(100):
            if self.sent.acquire(blocking=False):
                return
            page.wait_for_timeout(200)
        raise AssertionError("dashboard batch not sent")

    def run(self):
        asyncio.set_event_loop(self.loop)

        async def main():
            async with websockets.serve(self.handle, "127.0.0.1", 0, subprotocols=["ktm-watch"]) as server:
                self.port = server.sockets[0].getsockname()[1]
                self.ready.set()
                await asyncio.Future()
        try:
            self.loop.run_until_complete(main())
        except RuntimeError:
            pass


class ControlDashboard(Dashboard):
    """The worker side of ktmbot src/viewer/AGENTS.md: every client record is kept and answered."""
    def __init__(self):
        super().__init__([])
        self.records = []

    async def handle(self, socket):
        self.requests.append(socket.request.path)
        self.connected.set()
        await socket.send(record(SERVER, frame(104, role(6, 7810, 3390))) + record(LIVE))
        async for data in socket:
            kind, size = struct.unpack_from("<BI", data)
            assert size == len(data) - 5
            self.records.append((kind, data[5:]))
            if kind == HELLO:
                await socket.send(self.state("bot", False))
            elif kind == TAKE:
                assert data[5:] == CONTROL_TICKET.encode()
                await socket.send(self.state("yielding", True))
                await asyncio.sleep(1)
                await socket.send(self.state("human", True))
            elif kind == RETURN:
                await socket.send(self.state("returning", False, "Đã trả nhân vật lại cho bot."))
                await asyncio.sleep(1)
                await socket.send(self.state("bot", False))

    @staticmethod
    def state(name, mine, text=""):
        return record(CONTROL, json.dumps({
            "event": "state", "state": name, "mine": mine, "linked": True, "by": "", "code": "released" if text else "",
            "text": text, "map": 6, "x": 7810, "y": 3390, "yield_ms": 15000, "link_grace_ms": 30000,
            "idle_ms": 300000}, ensure_ascii=False).encode())

    def commands(self):
        return [struct.unpack_from("<H", body)[0] for kind, body in self.records if kind == PACKET]


def drive(browser, server, dashboard, assets, evidence):
    context = browser.new_context(viewport={"width": 1280, "height": 720}, service_workers="block")
    page_origin = server.origin + "/data"
    context.add_init_script("""window.watchRoute = %s; window.watchTicket = %s; window.ktmOrigin = %s; window.__loads = 1;
        window.watchControl = {state: "idle", ticket: null, watchTicket: null, error: null, request() {
            this.state = "pending"; setTimeout(() => { this.ticket = %s; this.state = "ready"; }, 300); }};""" % (
        json.dumps("ws://127.0.0.1:%d/watch/qa-bot" % dashboard.port), json.dumps(TICKET), json.dumps(page_origin),
        json.dumps(CONTROL_TICKET)))
    page = context.new_page()
    errors, loads = [], []

    def content(request):
        url = request.request.url
        if url.startswith(page_origin + "/"):
            name = urlsplit(url).path[6:]
            server.paths.setdefault(name, assets.parent.parent / name)
            return request.continue_()
        if url.startswith(server.origin + "/"):
            return request.continue_()
        errors.append("unexpected request " + url.split("?")[0])
        request.abort()

    context.route("**/*", content)
    page.on("domcontentloaded", lambda _: loads.append(1))
    page.on("pageerror", lambda e: errors.append("script error " + str(e)[:160]))

    def shoot(name):
        if evidence:
            page.screenshot(path=str(evidence / name))

    def press_control():
        page.mouse.click(*wait(page, "s.spectatorTargets && s.spectatorTargets.control", 30000)["spectatorTargets"]["control"])

    def steer():
        page.mouse.move(130, 590)
        page.mouse.down()
        page.mouse.move(220, 590, steps=4)
        page.wait_for_timeout(1500)
        page.mouse.up()
        page.wait_for_timeout(500)

    try:
        page.goto(server.origin, wait_until="domcontentloaded")
        wait(page, "s.playing && s.map === 6 && !s.uiIds.includes('map-loading') && s.spectatorControl?.grip === 'BOT'", 180000)
        steer()
        assert [kind for kind, _ in dashboard.records] == [HELLO], dashboard.records
        shoot("control-1-viewing.png")
        press_control()
        wait(page, "s.spectatorControl?.grip === 'ASKING'", 30000)
        shoot("control-2-asking.png")
        wait(page, "s.spectatorControl?.grip === 'MINE'", 30000)
        steer()
        shoot("control-3-mine.png")
        sent = dashboard.commands()
        assert sent[0] == 831 and 107 in sent and 23 not in sent, sent
        print("PASS Web control: viewing sent HELLO only, driving sent commands", sorted(set(sent)))
        press_control()
        state = wait(page, "s.spectatorControl?.grip === 'BOT'", 30000)
        count = len(dashboard.records)
        assert dashboard.records[-1][0] == RETURN and state["playing"] and state["map"] == 6, state
        steer()
        shoot("control-4-returned.png")
        assert len(dashboard.records) == count and len(dashboard.requests) == 1 and len(loads) == 1
        assert not errors, errors[:5]
        print("PASS Web control: returned on the same page and connection, nothing sent afterwards")
    except Exception:
        print("records", [k for k, _ in dashboard.records], "errors", errors[:5], "state", page.evaluate("window.__ktmObservation"))
        shoot("control-failure.png")
        raise
    finally:
        context.close()


def wait(page, condition, timeout, arg=None):
    page.wait_for_function("(arg) => { const s = window.__ktmObservation; return s && (" + condition + "); }",
                           arg=arg, timeout=timeout)
    return page.evaluate("window.__ktmObservation")


def watch(browser, server, dashboard, assets, evidence):
    doc = json.loads((assets / "catalog.json").read_text())
    context = browser.new_context(viewport={"width": 1280, "height": 720}, service_workers="block")
    route = "ws://127.0.0.1:%d/watch/qa-bot" % dashboard.port
    # Content comes from the page's own origin, as a dashboard serves it without CORS.
    page_origin = server.origin + "/data"
    context.add_init_script("window.watchRoute = %s; window.watchTicket = %s; window.ktmOrigin = %s;" % (
        json.dumps(route), json.dumps(TICKET), json.dumps(page_origin)))
    page = context.new_page()
    errors, logs, live_at = [], [], []
    # Keep every progress text the waiting dialog showed.
    context.add_init_script("""window.__progress = new Set(); setInterval(() => {
        const text = window.__ktmObservation?.spectatorProgress; if (text) window.__progress.add(text); }, 50);""")

    def content(request):
        url = request.request.url
        name = urlsplit(url).path[6:]
        if url.startswith(page_origin + "/") and (name in server.paths or re.fullmatch(
                r"regions/(?:(?:[0-9]{1,6}|voices|music|atlas|spells|spell-audio|cast-audio|auras|previews|ui|(?:layers|units)(?:-[A-Za-z0-9]+(?:\.[a-z0-9]+)?)?|base)(?:\.astc4x4)?\.json|[a-f0-9]{64}\.zip)", name)):
            server.paths.setdefault(name, assets.parent.parent / name)
            server.content.append(name)
            return request.continue_()
        if url.startswith(server.origin + "/") and not url.startswith(page_origin + "/"):
            return request.continue_()
        # The baked origin, SDK, voice, store and game gateway are never contacted.
        errors.append("unexpected request " + url.split("?")[0])
        request.abort()

    plates = [False]

    def log(entry):
        # A content tree from before the ASTC packs (#361) or the UI pack with the name plates has neither file. The client goes on without them.
        # Godot prints a warning's origin and backtrace as separate indented entries after it.
        plates[0] = "WARNING: NAME_PLATES" in entry.text or plates[0] and entry.text.startswith("   ")
        if plates[0] or "404" in entry.text and entry.location["url"].split("?")[0].endswith((".astc4x4.json", "/regions/ui.json")):
            return
        if "ERROR:" in entry.text or entry.type == "error":
            errors.append("engine or browser error " + entry.text[:160] + " " + entry.location["url"].split("?")[0])
        elif entry.text.startswith(("WATCH_", "ENTER_OK", "MAP_PRESENTED")):
            logs.append(entry.text[:120])
            if entry.text.startswith("WATCH_LIVE"):
                live_at.append(time.monotonic())

    context.route("**/*", content)
    page.on("console", log)
    page.on("pageerror", lambda e: errors.append("script error " + str(e)[:160]))
    try:
        page.goto(server.origin, wait_until="domcontentloaded")
        # The client opens the watch link once the content check has finished.
        for _ in range(900):
            if dashboard.connected.is_set():
                break
            page.wait_for_timeout(200)
        assert dashboard.connected.is_set(), "no watch connection"
        dashboard.next(page)
        state = wait(page, "s.playing && s.map === 6 && !s.uiIds.includes('map-loading') && s.spectator === arg",
                     150000, "Đang xem: QA-Bot")
        assert [state[k] for k in ("rid", "role", "level", "x", "y")] == [BOT, "QA-Bot", 12, 7810, 3390], state
        assert "login" not in state["uiIds"] and "role-select" not in state["uiIds"], state["uiIds"]
        applied = live_at[0] - dashboard.sent_at[0]
        progress = page.evaluate("[...window.__progress]")
        assert applied <= 5 and progress and all(t.startswith("Đang nạp trạng thái bot…") for t in progress), progress
        print("PASS Web spectator applied a snapshot of %d frames in %.2f s, progress %s" % (
            SNAPSHOT_FRAMES, applied, progress[-1]))
        if evidence:
            page.screenshot(path=str(evidence / "watch-map-6.png"))
        print("PASS Web spectator enters map 6 from the bot's 104 at its last position, label", state["spectator"])
        dashboard.next(page)
        state = wait(page, "s.playing && s.map === 35 && !s.uiIds.includes('map-loading') && s.hp === 180", 150000)
        assert state["spectator"] == "Đang xem: QA-Bot"
        print("PASS Web spectator follows the bot to map 35, death and revival at", state["x"], state["y"])
        dashboard.next(page)
        state = wait(page, "s.playing && s.map === 35 && s.x === 965 && s.y === 792", 30000)
        if evidence:
            page.screenshot(path=str(evidence / "watch-map-35.png"))
        print("PASS Web spectator walks the bot's 107 path to", state["x"], state["y"])
        dashboard.next(page)
        state = wait(page, "s.playing && s.map === 35 && s.x === 958 && s.y === 908", 30000)
        print("PASS Web spectator stops with the bot's 413 at", state["x"], state["y"])
        # No message for three seconds: the small rejoin label shows, the scene stays.
        state = wait(page, "s.spectatorNote === arg", 15000, "Bot đang vào lại game…")
        assert state["playing"] and state["map"] == 35 and state["spectator"] == "Đang xem: QA-Bot", state
        if evidence:
            page.screenshot(path=str(evidence / "watch-rejoining.png"))
        dashboard.next(page)
        state = wait(page, "s.playing && s.map === 6 && !s.uiIds.includes('map-loading') && s.x === 7700 && s.y === 3300",
                     150000)
        assert state["spectatorNote"] == "" and state["hp"] == 180, state
        print("PASS Web spectator rejoin label, then the new 104 moves the view to map 6 at", state["x"], state["y"])
        # #237: the bottom menu opens the bot's character panel locally, only to look.
        # The menu may already be open; the toggle then closes it.
        targets = wait(page, "s.spectatorTargets && (s.spectatorTargets.toggle || s.spectatorTargets.profile)", 60000)["spectatorTargets"]
        if "profile" not in targets:
            page.mouse.click(*targets["toggle"])
        # The menu slides for 0.2 s. A target read on the way is under another button by the time of the click.
        wait(page, """(() => {
            const at = String(s.spectatorTargets && s.spectatorTargets.profile || "");
            if (at !== window.__qaTarget) { window.__qaTarget = at; window.__qaSince = performance.now(); }
            return at && performance.now() - window.__qaSince > 1000;
        })()""", 30000)
        page.mouse.click(*wait(page, "s.spectatorTargets && s.spectatorTargets.profile", 30000)["spectatorTargets"]["profile"])
        state = wait(page, "s.spectatorPanels.includes('profile')", 30000)
        if evidence:
            page.screenshot(path=str(evidence / "watch-profile.png"))
        print("PASS Web spectator opens the character panel, panels", state["spectatorPanels"])
        dashboard.next(page)
        state = wait(page, "s.spectator.includes(arg) && s.uiIds.includes('dialog')", 30000, "Bot đã dừng")
        assert state["playing"] and state["map"] == 6, state
        if evidence:
            page.screenshot(path=str(evidence / "watch-ended.png"))
        print("PASS Web spectator end record shows", json.dumps(state["spectator"], ensure_ascii=False))
        page.wait_for_timeout(2000)
        assert dashboard.requests == ["/watch/qa-bot"]
        assert dashboard.protocols == ["ktm-watch, " + TICKET], dashboard.protocols
        assert dashboard.received == 0, dashboard.received
        assert not errors, errors[:5]
        assert any(line.startswith("WATCH_LIVE map=6") for line in logs), logs
        assert "catalog.json" in server.content and "regions/35.json" in server.content, server.content[:8]
        print("PASS Web spectator sent 0 bytes, subprotocol ktm-watch with the ticket, content", doc["version"], "from window.ktmOrigin", page_origin)
    except Exception:
        print("logs", logs[-12:], "errors", errors[:5], "state", page.evaluate("window.__ktmObservation"))
        if evidence:
            page.screenshot(path=str(evidence / "watch-failure.png"))
        raise
    finally:
        context.close()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--assets", required=True, type=Path, help="out/http/v2 with catalog.json and packs")
    parser.add_argument("--site", type=Path, help="an existing debug Web export instead of a new one")
    parser.add_argument("--evidence", type=Path, help="directory for three screenshots")
    args = parser.parse_args()
    if args.evidence:
        args.evidence.mkdir(parents=True, exist_ok=True)
    dashboard, control = Dashboard(stream()), ControlDashboard()
    for hub in (dashboard, control):
        threading.Thread(target=hub.run, daemon=True).start()
        assert hub.ready.wait(10)
    with tempfile.TemporaryDirectory() as tmp, sync_playwright() as pw:
        site = args.site
        if not site:
            site = Path(tmp) / "site"
            export(site, os.environ["GODOT_TPZ"])
        paths, _ = files(args.assets.resolve())
        with local_server(ThreadingHTTPServer, partial(Site, directory=str(site))) as server:
            server.calls, server.content = [], []
            server.origin = f"http://127.0.0.1:{server.server_port}"
            server.paths = paths
            browser = pw.chromium.launch(executable_path=os.environ.get("CHROMIUM"), args=["--enable-unsafe-swiftshader"])
            threading.Thread(target=server.serve_forever, daemon=True).start()
            try:
                watch(browser, server, dashboard, args.assets.resolve(), args.evidence)
                drive(browser, server, control, args.assets.resolve(), args.evidence)
                assert server.calls == [], server.calls
            finally:
                server.shutdown()
                browser.close()
    print("PASS Web spectator")


if __name__ == "__main__":
    main()
