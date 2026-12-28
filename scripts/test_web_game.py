"""Load the game in Chromium with local responses, without live accounts or devices."""
import argparse
import errno
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
import json
import os
import re
import secrets
from pathlib import Path
from socketserver import ThreadingTCPServer
import tempfile
import threading
from urllib.parse import parse_qs, urlsplit

from playwright.sync_api import sync_playwright

from export_web import export
from test_headless_journey import Game, SDK
from test_web_journey import build_gateway, gateway

CONTENT = "http://127.0.0.1:41980/"
FILES = {"catalog.json", "loading.png", "world.zip", "intro.zip", "actors.zip", "outfit.zip"}


class Site(SimpleHTTPRequestHandler):
    do_POST = SDK.do_POST

    def log_message(self, *_):
        pass

    def end_headers(self):
        self.send_header("Access-Control-Allow-Origin", self.server.origin)
        super().end_headers()

    def translate_path(self, path):
        if path.startswith("/data/") and path[6:] in self.server.paths:
            return str(self.server.paths[path[6:]])
        return super().translate_path(path)


def local_server(server_type, handler):
    # Avoid the fixed local development ports even if they happen to be free.
    for _ in range(12):
        port = 20000 + secrets.randbelow(9000)
        try:
            return server_type(("127.0.0.1", port), handler)
        except OSError as exc:
            if exc.errno != errno.EADDRINUSE:
                raise
    raise RuntimeError("No local test port available")


def files(assets):
    regions = assets.parent.parent / "regions"
    music = json.loads((regions / "music.json").read_text())["login"]
    assert re.fullmatch(r"regions/[a-f0-9]{64}\.zip", music["url"])
    audio = regions / Path(music["url"]).name
    assert audio.stat().st_size == music["size"]
    paths = {name: assets / name for name in FILES}
    paths.update({"regions/music.json": regions / "music.json", music["url"]: audio})
    return paths, music["url"]


def enter_map(page, game, errors, evidence):
    # Wait past the first observation so the selection scene has drawn.
    page.wait_for_function("""frame => window.__ktmObservation.frame > frame + 5""",
                           arg=page.evaluate("window.__ktmObservation.frame"))
    role_view = page.screenshot() if evidence else None
    page.mouse.click(1205, 690)
    page.wait_for_function("""() => {
        const state = window.__ktmObservation;
        return state.playing && state.map === 6 && state.loading === "none" &&
               !state.uiIds.includes("role-select");
    }""", timeout=78000)
    state = page.evaluate("window.__ktmObservation")
    assert [state[k] for k in ("rid", "role", "level", "money", "x", "y")] == [19, "P01234567", 10, 42, 7800, 3400]
    assert (state["hp"], state["mp"]) == (45, 60)
    page.wait_for_function("frame => window.__ktmObservation.frame > frame + 8", arg=state["frame"])
    assert not errors and game.calls == [20, 100, 101, 104, 105, 106]
    if evidence:
        map_view = page.screenshot()
        evidence.mkdir(exist_ok=True, parents=True)
        (evidence / "role-select.png").write_bytes(role_view)
        (evidence / "map-6.png").write_bytes(map_view)
    print("PASS Web map 6, play acknowledgement and role snapshot")


def sign_in(page, root, env, server, errors, args):
    with local_server(ThreadingTCPServer, Game) as game:
        game.level, game.godot, game.calls = 10, True, []
        # Life, mana and stamina pairs used by the existing mobile QA fixture.
        game.vitals = (45, 100, 60, 90, 4, 80)
        threading.Thread(target=game.serve_forever, daemon=True).start()
        try:
            with gateway(root, env, game.server_address[1], server.server_port) as (origin, config):
                assert origin == server.origin
                page.evaluate("config => { Object.assign(window, config) }", config)
                fixture = {"sdk_port": server.server_port, "game_port": game.server_address[1],
                           "login_marker": "fixture", "verify_marker": "fixture"}
                page.route(CONTENT + "session.json", lambda r: r.fulfill(
                    json=fixture, headers={"Access-Control-Allow-Origin": origin}))
                account, password = "qa01234567", secrets.token_hex(7)
                submitted = []

                def check_form(request):
                    if request.url == origin + "/LoginSDK.aspx":
                        fields = parse_qs(request.post_data or "")
                        submitted.append(fields.get("UserName") == [account] and fields.get("Password") == [password])

                page.on("request", check_form)
                # Same Expand canvas as the client (2230 x 1080 reference).
                for y, text in [(292, account), (357, password)]:
                    page.mouse.click(640, y)
                    page.keyboard.press("Control+a")
                    page.keyboard.type(text, delay=22)
                page.mouse.click(640, 468)
                page.wait_for_function("""() => {
                    const ids = window.__ktmObservation.uiIds;
                    return ids.includes("role-select") && !ids.includes("dialog");
                }""", timeout=16000)
                assert submitted == [True], "The form did not send the synthetic values"
                assert not errors and server.calls == ["/LoginSDK.aspx", "/VerifyAccount.aspx"]
                assert game.calls == [20, 100, 101]
                print("PASS Web login form through loopback gateway to role selection")
                if args.enter_map:
                    enter_map(page, game, errors, args.evidence)
        except Exception:
            print("SDK and game calls", server.calls, game.calls)
            raise
        finally:
            game.shutdown()


def login(browser, server, args, audio, root, env):
    assets = args.assets
    origin = server.origin
    doc = json.loads((assets / "catalog.json").read_text())
    required = {item["url"] for item in doc["packs"].values() if item["group"] == "required"}
    assert required and required <= FILES
    expected = required | {"catalog.json", "loading.png", "regions/music.json", audio}
    context = browser.new_context(viewport={"width": 1280, "height": 720}, service_workers="block")
    page = context.new_page()
    downloaded, logs, errors = [], [], []

    def route(request):
        url = request.request.url
        if url.startswith(CONTENT):
            name = urlsplit(url).path[1:]
            # The interface art is optional. Local packs without it answer an empty index.
            if name == "regions/ui.json" and not (args.enter_map and (assets.resolve().parent.parent / name).exists()):
                return request.fulfill(json={}, headers={"Access-Control-Allow-Origin": origin})
            if name not in expected and args.enter_map and re.fullmatch(
                    r"regions/(?:(?:[0-9]{1,6}|voices|music|atlas|spells|spell-audio|cast-audio|auras|previews|ui|(?:layers|units)(?:-[A-Za-z0-9]+(?:\.[a-z0-9]+)?)?)\.json|[a-f0-9]{64}\.zip)", name):
                server.paths[name] = assets.resolve().parent.parent / name
                return request.continue_(url=origin + "/data/" + name)
            if name in expected:
                downloaded.append(name)
                return request.continue_(url=origin + "/data/" + name)
        elif url.startswith(origin + "/"):
            return request.continue_()
        errors.append("unexpected request " + request.request.resource_type)
        request.abort()

    def log(message):
        if "ERROR:" in message.text or message.type == "error":
            errors.append("engine or browser error")
        elif message.text.startswith(("CONFIG_READY", "CACHE ", "VERIFIED ", "UPDATE_CONFIRM", "MAP_PRESENTED", "REGION_ASSETS_READY")):
            logs.append(message.text[:120])

    context.route("**/*", route)
    page.on("console", log)
    page.on("pageerror", lambda _: errors.append("script error"))
    try:
        with page.expect_console_message(lambda m: m.text == "VERIFIED " + audio or "ERROR:" in m.text, timeout=115000):
            page.goto(origin, wait_until="domcontentloaded")
        assert not errors and "VERIFIED " + audio in logs
        page.wait_for_function("""() => {
            const state = window.__ktmObservation;
            return state && state.uiIds.includes("login") && state.loading === "none";
        }""", timeout=15000)
        state = page.evaluate("window.__ktmObservation")
        assert state["scene"] == "Main" and not state["playing"] and state["rid"] == 0
        assert not errors and set(downloaded) == expected and len(downloaded) == len(expected)
        assert "CONFIG_READY " + doc["version"] in logs
        print("PASS Web login", doc["version"], len(required), "required packs, frame", state["frame"])
        if env:
            sign_in(page, root, env, server, errors, args)
    except Exception:
        print("Requests", downloaded[:15], "logs", logs[-6:], "errors", errors[:5],
              "state", page.evaluate("window.__ktmObservation?.uiIds"))
        raise
    finally:
        context.close()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--assets", required=True, type=Path)
    parser.add_argument("--sign-in", action="store_true", help="enter a synthetic account on the login form")
    parser.add_argument("--enter-map", action="store_true", help="play the selected fixture role on map 6")
    parser.add_argument("--evidence", type=Path, help="directory for the two synthetic UI screenshots")
    args = parser.parse_args()
    if (args.enter_map and not args.sign_in) or (args.evidence and not args.enter_map):
        parser.error("--evidence requires --enter-map, which requires --sign-in")
    with tempfile.TemporaryDirectory() as tmp, sync_playwright() as pw:
        site = Path(tmp) / "site"
        paths, audio = files(args.assets.resolve())
        export(site, os.environ["GODOT_TPZ"])
        env = build_gateway(Path(tmp)) if args.sign_in else None
        with local_server(ThreadingHTTPServer, partial(Site, directory=str(site))) as server:
            server.calls = []
            server.origin = f"http://127.0.0.1:{server.server_port}"
            server.paths = paths
            browser = pw.chromium.launch(executable_path=os.environ.get("CHROMIUM"), args=["--enable-unsafe-swiftshader"])
            threading.Thread(target=server.serve_forever, daemon=True).start()
            try:
                login(browser, server, args, audio, Path(tmp), env)
            finally:
                server.shutdown()
                browser.close()


if __name__ == "__main__":
    main()
