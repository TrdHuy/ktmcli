"""Make a valid archive with a single invalid animation for the emulator regression."""

from pathlib import Path
import hashlib
import json
import zipfile


def prepare_case(root: Path):
    base = root / "v2"
    target = root / "npc"
    target.mkdir(exist_ok=True)
    doc = json.loads((base / "catalog.json").read_bytes())
    doc["version"] = "npc"
    item = doc["packs"]["world"]
    path = target / item["url"]
    with (
        zipfile.ZipFile(base / item["url"]) as src,
        zipfile.ZipFile(path, "w") as output,
    ):
        for entry in src.infolist():
            data = src.read(entry)
            if entry.filename == "town.json":
                town = json.loads(data)
                # Pick an NPC in the initial viewport. All other rows remain unchanged.
                unit = min(
                    town["folks"], key=lambda u: (u[1] - 7800) ** 2 + (u[2] - 3400) ** 2
                )
                assert (
                    abs(unit[1] - 7800) < 450
                    and abs(unit[2] - 3400) < 250
                    and unit[4] > 0
                )
                unit[4] = 0
                data = json.dumps(town).encode()
            output.writestr(entry, data)
    item["size"] = path.stat().st_size
    item["sha256"] = hashlib.sha256(path.read_bytes()).hexdigest()
    (target / "catalog.json").write_text(json.dumps(doc))
    print("NPC fixture, zero frames, verified world digest", item["sha256"])
