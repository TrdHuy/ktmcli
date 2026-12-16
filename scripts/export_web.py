"""Export the actual game using the matching single-threaded Web template."""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
from zipfile import ZipFile

from client_stage import stage


def export(site, tpz, release=False):
    kind = "release" if release else "debug"
    site = site.resolve()
    if site.exists() and any(site.iterdir()):
        raise ValueError("Choose an empty output directory")
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        env, editor = stage(root)
        template = root / "web.zip"
        with ZipFile(tpz) as archive, archive.open(f"templates/web_nothreads_{kind}.zip") as source:
            with template.open("wb") as target:
                shutil.copyfileobj(source, target)
        # A single temporary preset keeps native export settings and credentials out of this build.
        (root / "client/export_presets.cfg").write_text(
            '[preset.0]\nname="Web"\nplatform="Web"\nrunnable=true\nexport_filter="all_resources"\n'
            'include_filter=""\nexclude_filter="check.gd,tests/*,infra/network/loopback.gd"\n'
            f'[preset.0.options]\ncustom_template/{kind}="{template.as_posix()}"\nvariant/thread_support=false\n')
        build = root / "web"
        build.mkdir()
        for action in (["--import"], [f"--export-{kind}", "Web", str(build / "index.html")]):
            result = subprocess.run(editor + action, env=env, capture_output=True, timeout=120)
            if result.returncode or b"ERROR:" in result.stderr:
                raise RuntimeError(result.stderr.decode(errors="replace")[:800])
        for suffix in ("html", "wasm", "js", "pck"):
            if not (build / ("index." + suffix)).stat().st_size:
                raise RuntimeError("Empty Web artifact " + suffix)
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
