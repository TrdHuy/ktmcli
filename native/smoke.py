"""Stage an opt-in smoke scene in the one project, restore it after export."""
import argparse
from contextlib import ExitStack
from hashlib import sha256
import os
from pathlib import Path
import shutil
import subprocess
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
PROJECT = ROOT / "client"
OUT = ROOT / "out/core"
STAGE = PROJECT / "infra/platform/core_probe"
SCENE = "res://infra/platform/core_probe/probe.tscn"
WEB = """
[preset.2]
name="Web"
platform="Web"
export_filter="all_resources"
exclude_filter="check.gd,tests/*,infra/network/loopback.gd"
[preset.2.options]
variant/thread_support=false
variant/extensions_support=true
"""


def godot(*args):
    command = [os.environ["G"], "--headless", "--path", str(PROJECT), *args]
    result = subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                            text=True, timeout=180)
    print(result.stdout, flush=True)
    result.check_returncode()
    return result.stdout


def verify_apk(apk):
    with ZipFile(apk) as archive:
        for abi in ("arm64-v8a", "x86_64"):
            name = f"libktmbridge.android.{abi.split('-')[0]}.so"
            binary = archive.read(f"lib/{abi}/{name}")
            if binary != (OUT / name).read_bytes():
                raise SystemExit(f"unexpected binary for {abi}")
            print(f"PASS packaged {abi} {sha256(binary).hexdigest()}")


def run(target, contracts=False, frozen=False):
    with ExitStack() as stack:
        STAGE.mkdir()
        stack.callback(shutil.rmtree, STAGE)
        cache = PROJECT / ".godot/extension_list.cfg"
        if cache.exists():
            stack.callback(cache.write_bytes, cache.read_bytes())
        else:
            stack.callback(cache.unlink, missing_ok=True)
        for name in ("ktmbridge.gdextension", "probe.tscn"):
            shutil.copy(ROOT / "native" / name, STAGE)
        for pattern in ("*.so", "*.dylib", "*.wasm", "*.xcframework"):
            for binary in OUT.glob(pattern):
                if binary.is_dir():
                    shutil.copytree(binary, STAGE / binary.name)
                else:
                    shutil.copy(binary, STAGE)
        if target != "host":
            config = PROJECT / "project.godot"
            presets = PROJECT / "export_presets.cfg"
            for file in (config, presets):
                stack.callback(file.write_bytes, file.read_bytes())
            original = 'run/main_scene="res://main.tscn"'
            if original not in config.read_text():
                raise SystemExit("Unexpected main scene")
            config.write_text(config.read_text().replace(original, f'run/main_scene="{SCENE}"'))
            package = "org.wayfarerlab.coreprobe.m3" if target == "android" else "org.wayfarerlab.coreprobe"
            options = presets.read_text().replace("org.wayfarerlab.audit", package)
            if target == "web":
                options += WEB
            if target == "android":
                options = options.replace("package/signed=true", "package/signed=false")
            presets.write_text(options)
        # Load at engine startup instead of late in the editor import scan.
        cache.parent.mkdir(exist_ok=True)
        cache.write_text("res://infra/platform/core_probe/ktmbridge.gdextension\n")
        godot("--import")
        output = godot("--scene", SCENE, "--quit-after", "30")
        if "KTMCORE_PASS api=1 platform=" not in output:
            raise SystemExit("host bridge failed")
        for feature in ("framing", "protobuf", "envelope", "activity", "combat", "inventory", "dialog"):
            script = ROOT / f"scripts/test_core_{feature}.gd"
            parity = godot("--script", str(script), "--quit-after", "30")
            if f"PASS core {feature} parity" not in parity or "ERROR:" in parity:
                raise SystemExit(f"native {feature} differs from GDScript")
        transport = godot("--script", str(ROOT / "scripts/test_core_transport.gd"), "--quit-after", "3000")
        if "PASS core TCP and WebSocket loopback" not in transport or "ERROR:" in transport:
            raise SystemExit("native transport loopback failed")
        if contracts or frozen:
            import sys
            sys.path.insert(0, str(ROOT / "scripts"))
        if frozen:
            import json
            from test_windows_vectors import frozen as vectors
            command = [os.environ["G"], "--headless", "--path", str(PROJECT), "--quit-after", "30",
                       "--script", str(ROOT / "scripts/test_core_envelope.gd"), "--", "--frozen"]
            payload = json.dumps(vectors(), separators=(",", ":")) + "\n"
            result = subprocess.run(command, input=payload, capture_output=True, text=True, timeout=30)
            if result.returncode or "ERROR:" in result.stderr or "PASS frozen envelopes 4 resources 6" not in result.stdout:
                raise SystemExit("Frozen envelope comparison failed")
            print("PASS frozen envelopes 4 resources 6")
        if contracts:
            from compare_reference import compare, compare_direct
            compare_direct(str(ROOT / "scripts/test_core_protobuf.gd"))
            models = (ROOT / "scripts/reference/contracts.txt").read_text().splitlines()
            compare("activities", "activities", 160, models, ["ClientTools", "zlib.net"],
                    test_script=str(ROOT / "scripts/test_core_activity.gd"))
            compare("contracts", "contracts", 700, models, ["ClientTools", "zlib.net"],
                    test_script=str(ROOT / "scripts/test_core_protobuf.gd"))
        if target == "host":
            return
        folder = OUT / target
        folder.mkdir(exist_ok=True)
        artifact = folder / {"ios": "Probe.ipa", "android": "probe.apk", "web": "index.html"}[target]
        godot("--export-release", {"ios": "iOS", "android": "Android", "web": "Web"}[target], str(artifact))
        if target == "android":
            verify_apk(artifact)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("target", choices=("host", "android", "ios", "web"))
    parser.add_argument("--contracts", action="store_true", help="compare pinned Unity DTO vectors")
    parser.add_argument("--frozen", action="store_true", help="compare private Windows envelope vectors")
    args = parser.parse_args()
    try:
        run(args.target, args.contracts, args.frozen)
    finally:
        if not STAGE.exists():
            godot("--import")
