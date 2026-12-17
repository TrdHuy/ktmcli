"""Stage native framing only for one isolated build or test of the real client."""
import argparse
from contextlib import ExitStack
from pathlib import Path
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]
# Each area reads ktmcore/<name> with script, compare or native.
AREAS = (
    "session",
    "scene",
    "gameplay",
    "combat_frames",
    "resource_blocks",
    "spatial",
    "service_io",
    "typed",
    "roles",
    "framing",
    "direct",
    "dates",
    "navigation",
    "skill_support",
    "entry",
    "contacts",
    "team",
    "groups",
    "goods",
    "server_switch",
    "welfare",
    "population",
    "actor_turns",
    "dialog",
    "clock",
    "pulse",
    "skill_tree",
    "gear",
    "travel",
    "tasks",
    "commerce",
    "crafting",
    "forge",
    "battle",
    "draw",
    "calendar",
    "protocol",
    "trade",
    "warehouse",
    "stalls",
    "shop",
    "orders",
    "legacy",
)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=("compare", "native"))
    parser.add_argument("command", nargs=argparse.REMAINDER)
    args = parser.parse_args()
    if not args.command:
        parser.error("expected a build or test command")
    project = ROOT / "client"
    config = project / "project.godot"
    stage = project / "infra/platform/core_probe"
    cache = project / ".godot/extension_list.cfg"
    cache.parent.mkdir(exist_ok=True)
    with ExitStack() as stack:
        stage.mkdir()
        stack.callback(shutil.rmtree, stage)
        for path in (config, cache):
            if path.exists():
                stack.callback(path.write_bytes, path.read_bytes())
            else:
                stack.callback(path.unlink, missing_ok=True)
        shutil.copy(ROOT / "native/ktmbridge.gdextension", stage)
        for binary in (ROOT / "out/core").glob("libktmbridge.*.so"):
            shutil.copy(binary, stage)
        if not (stage / "libktmbridge.linux.x86_64.so").is_file():
            raise SystemExit("Run bash native/build.sh linux first")
        cache.write_text("res://infra/platform/core_probe/ktmbridge.gdextension\n")
        tcp = "true" if args.mode == "native" else "false"
        with config.open("a") as stream:
            stream.write("\n[ktmcore]\n" + "".join(f'{key}="{args.mode}"\n' for key in AREAS) + f"tcp={tcp}\n")
        raise SystemExit(subprocess.call(args.command, cwd=ROOT))


if __name__ == "__main__":
    main()
