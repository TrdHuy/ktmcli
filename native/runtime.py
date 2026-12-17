"""Stage native framing only for one isolated build or test of the real client."""
import argparse
from contextlib import ExitStack
from pathlib import Path
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]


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
            stream.write(f'\n[ktmcore]\ncombat_frames="{args.mode}"\nresource_blocks="{args.mode}"\nspatial="{args.mode}"\nservice_io="{args.mode}"\ntyped="{args.mode}"\nroles="{args.mode}"\nframing="{args.mode}"\ndirect="{args.mode}"\ndates="{args.mode}"\nnavigation="{args.mode}"\ntcp={tcp}\nskill_support="{args.mode}"\nentry="{args.mode}"\ncontacts="{args.mode}"\nteam="{args.mode}"\ngroups="{args.mode}"\ngoods="{args.mode}"\nserver_switch="{args.mode}"\nwelfare="{args.mode}"\npopulation="{args.mode}"\nactor_turns="{args.mode}"\ndialog="{args.mode}"\nclock="{args.mode}"\npulse="{args.mode}"\nskill_tree="{args.mode}"\ngear="{args.mode}"\ntravel="{args.mode}"\ntasks="{args.mode}"\ncommerce="{args.mode}"\ncrafting="{args.mode}"\nforge="{args.mode}"\nbattle="{args.mode}"\ndraw="{args.mode}"\ncalendar="{args.mode}"\n')
        raise SystemExit(subprocess.call(args.command, cwd=ROOT))


if __name__ == "__main__":
    main()
