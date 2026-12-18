"""Publish one complete map index for the optional download reward."""

import hashlib
import json
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

from catalogs import maps
from inputs import read


def definitions():
    return maps(ET.fromstring(read("Client", "Assets/config/mapconfig.xml")))


def checked_index(destination, expected):
    rows = []
    checked = {}
    for key in sorted(expected):
        row = json.loads((destination / f"{key}.json").read_text(encoding="utf8"))
        if row["map"] != key or row["side"] not in (128, 256, 512, 1024):
            raise ValueError(f"Invalid region {key}")
        bounds = row["bounds"]
        if (len(bounds) != 4 or any(type(n) is not int or not 1 <= n <= row["side"] * 20 for n in bounds)
                or max(bounds[2:]) >= row["side"]):
            raise ValueError(f"Invalid bounds for region {key}")
        for part in ("grid", "images"):
            item = row[part]
            digest = item["sha256"]
            if not re.fullmatch("[0-9a-f]{64}", digest) or item["url"] != f"regions/{digest}.zip":
                raise ValueError(f"Invalid {part} path for region {key}")
            if digest not in checked:
                path = destination / f"{digest}.zip"
                size = path.stat().st_size
                if not 0 < size <= 67108864:
                    raise ValueError(f"Invalid {part} size for region {key}")
                with path.open("rb") as stream:
                    if hashlib.file_digest(stream, "sha256").hexdigest() != digest:
                        raise ValueError(f"Invalid {part} hash for region {key}")
                checked[digest] = size
            if type(item["size"]) is not int or item["size"] != checked[digest]:
                raise ValueError(f"Mismatched {part} size for region {key}")
        rows.append(row)
    return rows


def build(destination, ids=None):
    root = Path(destination)
    target = root / "offline.json"
    # A partial rebuild must not leave a stale full index available.
    target.unlink(missing_ok=True)
    expected = set(definitions())
    if not expected or (ids is not None and set(map(int, ids)) != expected):
        raise ValueError("Expected the complete map set")
    rows = checked_index(root, expected)
    tmp = target.with_suffix(".json.part")
    tmp.write_text(json.dumps(rows, separators=(",", ":")), encoding="utf8")
    tmp.replace(target)
    print("PASS offline index", len(rows), "maps")


if __name__ == "__main__":
    build(Path(sys.argv[1]) if len(sys.argv)>1 else Path("out/regions"))
