"""Split the update background out of existing fixtures without rerunning Unity conversion."""

import argparse
import hashlib
import json
from pathlib import Path
import shutil
import tempfile
import zipfile


def publish(folder, data):
    if not data.startswith(b"\x89PNG\r\n\x1a\n") or len(data) > 64 * 1024 * 1024:
        raise ValueError("Invalid loading image")
    (folder / "loading.png").write_bytes(data)
    return {
        "url": "loading.png",
        "size": len(data),
        "sha256": hashlib.sha256(data).hexdigest(),
        "md5": hashlib.md5(data, usedforsecurity=False).hexdigest(),
    }


def split(source, destination):
    if destination.exists():
        raise FileExistsError(destination)
    destination.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=destination.parent) as temp:
        result = Path(temp) / "http"
        converted = {}
        for revision in ("v1", "v2", "v3"):
            base = source / revision
            doc = json.loads((base / "catalog.json").read_bytes())
            if "loading" in doc:
                raise ValueError(f"{revision} already has a separate image")
            folder = result / revision
            folder.mkdir(parents=True)
            for name, entry in doc["packs"].items():
                if name not in {"world", "actors", "intro", "outfit"} or entry["url"] != name + ".zip":
                    raise ValueError(f"Unexpected pack {name}")
                item = base / entry["url"]
                digest = hashlib.sha256(item.read_bytes()).hexdigest()
                if item.stat().st_size != entry["size"] or digest != entry["sha256"]:
                    raise ValueError(f"Invalid source pack {item}")
                if name != "world":
                    shutil.copyfile(item, folder / item.name)
                    continue
                target = folder / item.name
                if digest in converted:
                    previous, image = converted[digest]
                    shutil.copyfile(previous, target)
                else:
                    with zipfile.ZipFile(item) as src, zipfile.ZipFile(target, "w") as dst:
                        image = src.read("download_back.png")
                        for info in src.infolist():
                            if info.filename != "download_back.png":
                                dst.writestr(info, src.read(info))
                    converted[digest] = target, image
                doc["loading"] = publish(folder, image)
                entry.update(size=target.stat().st_size, sha256=hashlib.sha256(target.read_bytes()).hexdigest())
            (folder / "catalog.json").write_text(json.dumps(doc, sort_keys=True, indent=2))
        # Never label a migrated local fixture as a clean build of current inputs.
        (result / "mode").write_text("v1")
        result.rename(destination)
    print(f"PASS startup image split, {len(converted)} unique world packs")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path, help="Existing HTTP fixture directory")
    parser.add_argument("destination", type=Path, help="New sibling directory for scripts/serve.py")
    args = parser.parse_args()
    split(args.source.resolve(), args.destination.resolve())
