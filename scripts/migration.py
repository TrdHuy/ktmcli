"""Join the exact upstream tree to a small, reviewed port ledger."""

import argparse
import csv
import subprocess
from collections import Counter
from pathlib import Path

from inputs import CLIENT, ROOT

LEDGER = Path("docs/migration/coverage.tsv")
HEADER = ["source", "blob", "state", "target", "pr", "evidence"]
FOLDERS = [
    "Utilities",
    "Entities",
    "Loader",
    "Network",
    "Factory",
    "Control",
    "Logic",
    "UI",
]
OTHER = {
    "Assets/Plugins": "plugins",
    "Assets/Tests": "tests",
    "Assets/Editor": "editor",
    "tools": "tools",
    "tests": "tests",
    "MobilePostProcess": "effects",
}


def classify(path):
    if not path.lower().endswith(".cs"):
        return Path(path).suffix.lower() or "other"
    for folder, group in OTHER.items():
        if path.startswith(folder + "/"):
            return group
    parts = Path(path).parts
    if parts[:3] == ("Assets", "Scripts", "Server"):
        return "M2"
    if parts[:3] == ("Assets", "Scripts", "FSPlay"):
        if len(parts) == 4 or parts[3] in ("Common", "Drawing", "GameFramework"):
            return "M1"
        if parts[3] == "GameEngine":
            return "M3"
        if parts[3] == "KiemVu":
            if len(parts) == 5 or parts[4] == "Debug":
                return "M12"
            if parts[4] in FOLDERS:
                return f"M{4 + FOLDERS.index(parts[4])}"
    raise ValueError(f"Unclassified C# file: {path}")


def tree(repo, rev):
    data = subprocess.check_output(
        [
            "git",
            "-C",
            repo,
            "ls-tree",
            "-r",
            "-z",
            "--full-tree",
            "--end-of-options",
            rev,
        ]
    )
    result = {}
    for entry in data.split(b"\0"):
        if entry:
            header, name = entry.split(b"\t", 1)
            result[name.decode()] = header.split()[-1].decode()
    return result


def changes(before, after):
    return [
        ("added" if p not in before else "deleted" if p not in after else "changed", p)
        for p in sorted(before.keys() | after.keys())
        if before.get(p) != after.get(p)
    ]


def audit(files, records):
    reviewed = {}
    for row in records:
        name, blob, state, target, pr, evidence = row
        if name in reviewed or files.get(name) != blob:
            raise ValueError(f"Duplicate, stale or unknown source: {name}")
        if state not in {"PARTIAL", "PORTED", "VERIFIED", "REPLACED", "EXCLUDED"}:
            raise ValueError(f"Bad state: {state}")
        if not pr.isdecimal() or int(pr) < 1 or not evidence:
            raise ValueError(f"Missing review or evidence: {name}")
        for index, path in enumerate([target, evidence]):
            if index == 1 and path.startswith("https://github.com/TrdHuy/ktmcli/"):
                continue
            local = Path(path)
            if (
                local.is_absolute()
                or not local.resolve().is_relative_to(Path.cwd())
                or not local.is_file()
            ):
                raise ValueError(f"Missing local path: {path}")
        if state in {"VERIFIED", "REPLACED", "EXCLUDED"} and not evidence.startswith(
            "https://github.com/TrdHuy/ktmcli/"
        ):
            raise ValueError(f"Link acceptance or owner decision: {name}")
        reviewed[name] = row
    return [reviewed.get(p, [p, files[p], "TODO", "", "", ""]) for p in sorted(files)]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--compare", help="also fail on drift against a local reference"
    )
    parser.add_argument("--require-complete", action="store_true")
    args = parser.parse_args()
    repo = ROOT / "Client"
    files = tree(repo, CLIENT)
    with LEDGER.open() as handle:
        reader = csv.reader(handle, delimiter="\t")
        if next(reader) != HEADER:
            raise ValueError("Unexpected ledger columns")
        rows = audit(files, reader)
    dest = Path("out/migration")
    dest.mkdir(parents=True, exist_ok=True)
    counts = Counter()
    states = Counter()
    with (dest / "inventory.tsv").open("w") as handle:
        out = csv.writer(handle, delimiter="\t", lineterminator="\n")
        out.writerow(["group", *HEADER])
        for row in rows:
            group = classify(row[0])
            out.writerow([group, *row])
            counts[group] += 1
            if row[0].lower().endswith(".cs"):
                states[row[2]] += 1
    print("Snapshot", CLIENT, "entries", len(files), "C#", states.total(), dict(states))
    print(
        "Scripts",
        sum(counts[f"M{i}"] for i in range(1, 13)),
        dict(sorted(counts.items())),
    )
    if args.compare:
        drift = changes(files, tree(repo, args.compare))
        for kind, p in drift:
            print(kind, p)
        if drift:
            raise SystemExit(f"{len(drift)} upstream differences")
    if args.require_complete and any(
        r[2] not in {"VERIFIED", "REPLACED", "EXCLUDED"}
        for r in rows
        if r[0].endswith(".cs")
    ):
        raise SystemExit("Open C# rows remain")


if __name__ == "__main__":
    main()
