"""Export the actual game using the matching single-threaded Web template."""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
from zipfile import ZipFile

from client_stage import stage


def build_project(project, site, editor, env, tpz, kind, *, probe=False):
    template = project.parent / "web.zip"
    with ZipFile(tpz) as archive, archive.open(f"templates/web_{'' if probe else 'dlink_'}nothreads_{kind}.zip") as source:
        with template.open("wb") as target:
            shutil.copyfileobj(source, target)
    # The game loads ktmcore as a side module. Isolated probes do not need it.
    # Both use the same temporary single-threaded preset.
    exclude = "" if probe else "*/tests/*,app/check.gd,src/infra/network/loopback.gd"
    (project / "export_presets.cfg").write_text(
        '[preset.0]\nname="Web"\nplatform="Web"\nrunnable=true\nexport_filter="all_resources"\n'
        f'include_filter=""\nexclude_filter="{exclude}"\n[preset.0.options]\n'
        f'custom_template/{kind}="{template.as_posix()}"\nvariant/thread_support=false\n'
        + ("variant/extensions_support=false\nhtml/export_icon=false\n" if probe else "variant/extensions_support=true\n"))
    actions = [] if probe else [["--import"]]
    actions.append([f"--export-{kind}", "Web", str(site / "index.html")])
    for action in actions:
        result = subprocess.run(editor + action, env=env, capture_output=True, timeout=120)
        if result.returncode or b"ERROR:" in result.stderr:
            raise RuntimeError(result.stderr.decode(errors="replace")[:800])
    for suffix in ("html", "wasm", "js", "pck"):
        if not (site / ("index." + suffix)).stat().st_size:
            raise RuntimeError("Empty Web artifact " + suffix)


def export_probe(project, site, godot, tpz):
    env = dict(PATH=os.environ["PATH"], HOME=str(project.parent), XDG_DATA_HOME=str(project.parent / "data"))
    build_project(project, site, [godot, "--headless", "--path", str(project)], env, tpz, "debug", probe=True)


def export(site, tpz, release=False):
    kind = "release" if release else "debug"
    site = site.resolve()
    if site.exists() and any(site.iterdir()):
        raise ValueError("Choose an empty output directory")
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        env, editor = stage(root)
        build = root / "web"
        build.mkdir()
        build_project(root / "client", build, editor, env, tpz, kind)
        site.parent.mkdir(parents=True, exist_ok=True)
        if site.exists():
            site.rmdir()
        shutil.move(build, site)
        print("PASS Web", kind, "main.tscn", sum(p.stat().st_size for p in site.iterdir()), "bytes")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--tpz", type=Path, default=os.environ.get("GODOT_TPZ"), required="GODOT_TPZ" not in os.environ)
    parser.add_argument("--release", action="store_true")
    args = parser.parse_args()
    export(args.output, args.tpz, args.release)
