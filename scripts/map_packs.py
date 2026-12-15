"""Build optional terrain packs outside the APK from pinned map definitions and Unity bundles."""

import argparse
import hashlib
import io
import json
import math
import os
import xml.etree.ElementTree as ET
import zipfile
from importlib.metadata import version
from multiprocessing import Pool
from pathlib import Path

from catalogs import maps
from inputs import REPOS, git, read
from region_data import actor_names, decode, installed, markers

DEST = Path("out/regions")
CACHE = Path("out/region-cache")
ENCODER = f"{version('UnityPy')}:{version('Pillow')}:webp-rgb-89-3"


def objects(repo, prefix):
    paths = {}
    for line in (
        git(repo, "ls-tree", "-r", REPOS[repo], "--", prefix).decode().splitlines()
    ):
        meta, path = line.split("\t")
        key = path.lower()
        if key in paths:
            raise ValueError(path)
        paths[key] = meta.split()[-1]
    return paths


def blob(repo, oid):
    return git(repo, "cat-file", "blob", oid)


def plan():
    images = objects("ClientResources", "Map")
    grids = installed(images, ET.fromstring(read("ClientResources", "UpdateList.xml")))
    definitions = maps(ET.fromstring(read("Client", "Assets/config/mapconfig.xml")))
    for key, row in definitions.items():
        # Several map IDs share artwork but have their own collision and zone masks.
        path = row["ImageFolder"].lower()
        prefix = "map/" + path.split("/")[-2] + "/data/" + path + "/"
        count = row["HorizontalCount"] * row["VerticalCount"]
        tiles = [images[prefix + str(i) + ".unity3d"] for i in range(1, count + 1)]
        yield int(key), tiles, grids[row["Code"].lower()]


def tile(oid):
    file = CACHE / (oid + ".webp")
    receipt = CACHE / (oid + ".sha256")
    if file.exists() and receipt.exists():
        expected = ENCODER + ":" + hashlib.sha256(file.read_bytes()).hexdigest()
        if receipt.read_text() == expected:
            return False
    import UnityPy

    bundle = UnityPy.load(blob("ClientResources", oid))
    tex = next(
        entry.read() for entry in bundle.objects if entry.type.name == "Texture2D"
    )
    image = tex.image.convert("RGB")
    if image.size != (2048, 2048):
        raise ValueError((oid, image.size))
    tmp = file.with_suffix(".tmp")
    image.save(tmp, "WEBP", quality=89, method=3)
    os.replace(tmp, file)
    receipt.write_text(ENCODER + ":" + hashlib.sha256(file.read_bytes()).hexdigest())
    return True


def pack(files):
    block = io.BytesIO()
    with zipfile.ZipFile(block, "w") as z:
        for name, data in files:
            method = (
                zipfile.ZIP_DEFLATED if name.endswith(".bin") else zipfile.ZIP_STORED
            )
            z.writestr(zipfile.ZipInfo(name), data, compress_type=method)
    data = block.getvalue()
    digest = hashlib.sha256(data).hexdigest()
    filename = digest + ".zip"
    path = DEST / filename
    if not path.exists() or hashlib.sha256(path.read_bytes()).hexdigest() != digest:
        tmp = path.with_suffix(f".{os.getpid()}.tmp")
        tmp.write_bytes(data)
        os.replace(tmp, path)
    return {"url": "regions/" + filename, "size": len(data), "sha256": digest}


def build(ids, workers):
    DEST.mkdir(exist_ok=True, parents=True)
    CACHE.mkdir(exist_ok=True, parents=True)
    jobs = list(plan())
    all_ids = [row[0] for row in jobs]
    if ids:
        jobs = [j for j in jobs if j[0] in ids]
        if {j[0] for j in jobs} != ids:
            raise ValueError("Unknown map")
    unique = list(dict.fromkeys(oid for _, tiles, _ in jobs for oid in tiles))
    print("Maps", len(jobs), "unique tiles", len(unique), flush=True)
    with Pool(processes=workers, maxtasksperchild=64) as pool:
        changed = 0
        for i, result in enumerate(pool.imap(tile, unique), 1):
            changed += result
            if i % 50 == 0 or i == len(unique):
                print("Tiles", i, "rebuilt", changed, flush=True)
    artwork = {}
    names = actor_names()
    configs = dict(decode({oid: blob("ClientResources", oid) for _, _, oid in jobs}))
    for key, tiles, oid in jobs:
        config = configs[oid]
        obs, blur = config["obs.txt"], config["blur.txt"]
        grid = ET.fromstring(config["obs.xml"])
        dims = [
            int(grid.attrib[k])
            for k in (
                "MapWidth",
                "MapHeight",
                "OriginGridSizeXNum",
                "OriginGridSizeYNum",
            )
        ]
        side = math.isqrt(len(obs))
        if (
            side * side != len(obs)
            or len(obs) != len(blur)
            or side not in (128, 256, 512, 1024)
        ):
            raise ValueError((key, len(obs), len(blur)))
        group = tuple(tiles)
        if group not in artwork:
            artwork[group] = pack(
                (f"t{i}.webp", (CACHE / (oid + ".webp")).read_bytes())
                for i, oid in enumerate(tiles, 1)
            )
        points = markers(config, names)
        masks = pack(
            [
                ("land.bin", obs),
                ("zones.bin", blur),
                ("points.json", json.dumps(points, ensure_ascii=False).encode()),
            ]
        )
        doc = {
            "map": key,
            "bounds": dims,
            "side": side,
            "images": artwork[group],
            "grid": masks,
        }
        tmp = DEST / f"{key}.tmp"
        tmp.write_text(json.dumps(doc, sort_keys=True))
        os.replace(tmp, DEST / f"{key}.json")
    from offline_maps import build as build_index
    if all((DEST / f"{key}.json").is_file() for key in all_ids):
        build_index(DEST, all_ids)
    else:
        (DEST / "offline.json").unlink(missing_ok=True)
    print("PASS", len(jobs), "maps", len(artwork), "image packs", flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("maps", nargs="*", type=int)
    parser.add_argument("--workers", type=int, default=2)
    args = parser.parse_args()
    build(set(args.maps), args.workers)
