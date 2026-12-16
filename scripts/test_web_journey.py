"""Run the backend probe with a debug WebAssembly build and a pinned loopback gateway."""
from functools import partial
import json
import os
from pathlib import Path
import selectors
import shutil
import subprocess
import tempfile

from playwright.sync_api import sync_playwright
from test_gateway import HERE, prepare
from test_headless_journey import SDK, services
from test_web_gateway import Quiet, build_site


class Site(Quiet):
    do_POST = SDK.do_POST


def export(godot, project, site):
    driver = Path("infra/network/driver")
    shutil.copytree(HERE.parent / "client" / driver, project / driver,
                    ignore=shutil.ignore_patterns("*.uid"))
    shutil.copy(HERE / "journey_fixture.gd", project)
    shutil.copy(HERE / "test_web_journey.gd", project / "peer.gd")
    build_site(godot, project, site)


def visit(browser, host, resume):
    with selectors.DefaultSelector() as events:
        events.register(host.stdout, selectors.EVENT_READ)
        if not events.select(timeout=10):
            raise TimeoutError("Gateway did not start")
    data = json.loads(host.stdout.readline())
    key = "127.0.0.1:" + str(data["port"])
    page = browser.new_page()
    errors = []
    page.on("console", lambda message: errors.append(True) if "ERROR:" in message.text else None)
    page.on("pageerror", lambda error: errors.append(True))
    try:
        page.add_init_script("Object.assign(window," + json.dumps({
            "peerPort": data["port"], "gatewayRoutes": {key: data["endpoint"]},
            "gatewayTickets": {key: data["ticket"]}, "resume": resume}) + ")")
        page.goto(data["origin"], wait_until="domcontentloaded")
        page.wait_for_function("window.peerResult === 'pass'", timeout=18000)
        assert not errors, "Browser probe reported a runtime error"
    finally:
        page.close()


def run(root, env, browser, site, resume):
    with services(True, resume, partial(Site, directory=str(site))) as (sdk, game):
        ports = f"{game},{sdk}"
        with subprocess.Popen(["dotnet", "Probe/bin/Release/net8.0/Probe.dll"], cwd=root,
                              env=dict(env, QA_LOCAL_PORTS=ports), stdin=subprocess.PIPE,
                              stdout=subprocess.PIPE) as host:
            try:
                visit(browser, host, resume)
                host.communicate(input=b"done\n", timeout=6)
                assert host.returncode == 0
            finally:
                if host.poll() is None:
                    host.kill()


def main():
    with tempfile.TemporaryDirectory() as tmp, sync_playwright() as pw:
        root = Path(tmp)
        env = dict(PATH=os.environ["PATH"], HOME=tmp, NO_PROXY="*", DOTNET_NOLOGO="1",
                   DOTNET_CLI_TELEMETRY_OPTOUT="1", DOTNET_CLI_HOME=tmp)
        prepare(root)
        subprocess.run(["dotnet", "build", "Probe/Probe.csproj", "-c", "Release", "-v:q"],
                       check=True, env=env, cwd=root, timeout=60)
        site = root / "site"
        site.mkdir()
        export(os.environ.get("G", "godot"), root / "project", site)
        browser = pw.chromium.launch(executable_path=os.environ.get("CHROMIUM"), args=["--enable-unsafe-swiftshader"])
        try:
            for resume in (False, True):
                run(root, env, browser, site, resume)
        finally:
            browser.close()
        print("PASS WebAssembly Chromium fresh/resume, SDK and game gateway, level and reconnect")


if __name__ == "__main__":
    main()
