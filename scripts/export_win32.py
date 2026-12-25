"""Export a release Windows x86 game with the pinned editor templates, without Wine."""
import argparse
import os
from pathlib import Path
import shutil
import struct
import subprocess
import tempfile
from zipfile import ZipFile

from client_stage import stage


def inspect_exe(path):
    with path.open("rb") as binary:
        if binary.read(2) != b"MZ":
            raise ValueError("Invalid DOS header")
        binary.seek(60)
        pe = int.from_bytes(binary.read(4), "little")
        binary.seek(pe)
        sig, machine, sections, _, _, _, size, flags = struct.unpack("<4sHHIIIHH", binary.read(24))
        if sig != b"PE\0\0" or machine != 0x14C or not flags & 2 or flags & 0x2000:
            raise ValueError("Expected an executable for i386")
        header = binary.read(size)
        if len(header) < 70 or header[:2] != b"\x0b\x01" or header[68:70] != b"\x02\x00":
            raise ValueError("Expected a Windows GUI PE32 image")
        names = []
        for _ in range(sections):
            name, length, offset = struct.unpack("<8s8xII16x", binary.read(40))
            if offset + length > path.stat().st_size:
                raise ValueError("Truncated section")
            names.append(name.rstrip(b"\0").decode("ascii"))
        if ".text" not in names:
            raise ValueError("Missing executable section")
        return names


def export(output, tpz):
    if output.suffix.lower() != ".exe":
        raise ValueError("Expected an .exe path")
    output = output.absolute()
    if output.exists() or output.with_suffix(".pck").exists():
        raise FileExistsError("Choose an unused game name")
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        env, editor = stage(root)
        template = root / "win32.exe"
        with ZipFile(tpz) as bundle, bundle.open("templates/windows_release_x86_32.exe") as source:
            with template.open("wb") as target:
                shutil.copyfileobj(source, target)
        (root / "client/export_presets.cfg").write_text(
            '[preset.0]\nname="Win32"\nplatform="Windows Desktop"\nrunnable=true\n'
            'export_filter="all_resources"\ninclude_filter=""\nexclude_filter="*/tests/*,app/check.gd,src/infra/network/loopback.gd"\n'
            f'[preset.0.options]\ncustom_template/release="{template.as_posix()}"\n'
            'debug/export_console_wrapper=0\nbinary_format/architecture="x86_32"\n'
            'binary_format/embed_pck=false\napplication/modify_resources=false\n')
        build = root / "build"
        build.mkdir()
        artifact = build / output.name
        for action in (["--import"], ["--export-release", "Win32", str(artifact)]):
            result = subprocess.run(editor + action, env=env, capture_output=True, timeout=120)
            if result.returncode or b"ERROR:" in result.stderr:
                raise RuntimeError(result.stderr.decode(errors="replace")[:800])
        sections = inspect_exe(artifact)
        pack = artifact.with_suffix(".pck")
        with pack.open("rb") as source:
            if source.read(4) != b"GDPC":
                raise ValueError("Missing Godot pack header")
        if set(build.iterdir()) != {artifact, pack}:
            raise ValueError("Unexpected Windows sidecar files")
        output.parent.mkdir(parents=True, exist_ok=True)
        shutil.move(pack, output.with_suffix(".pck"))
        shutil.move(artifact, output)
        print("PASS Win32 PE32 GUI", output.stat().st_size, "bytes, sections", ", ".join(sections))


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--tpz", type=Path, default=os.environ.get("GODOT_TPZ"), required="GODOT_TPZ" not in os.environ)
    args = parser.parse_args()
    export(args.output, args.tpz)
