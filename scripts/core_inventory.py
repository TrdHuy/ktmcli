"""Check the M0 path inventory and exact Unity coverage join."""
import argparse
import csv
import io
import re
import subprocess
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DOCS = ROOT / "docs/migration"
TABLE = DOCS / "core.tsv"
FIELDS = ("script", "milestone", "destination", "state", "evidence", "unity_sources")
STATES = ("TODO", "PORTING", "PARITY_PASS", "INTEGRATED", "VERIFIED")


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT, text=True)


def rows(path, snapshot=""):
    if snapshot:
        data = git("show", f"{snapshot}:{path.relative_to(ROOT)}")
        yield from csv.DictReader(io.StringIO(data), delimiter="\t")
        return
    with path.open(encoding="utf-8", newline="") as stream:
        yield from csv.DictReader(stream, delimiter="\t")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--refresh", action="store_true", help="update Unity links only")
    parser.add_argument("--snapshot", default="", help="PR head SHA for the inventory on a stacked merge")
    args = parser.parse_args()
    if args.snapshot:
        if args.refresh or not re.fullmatch(r"[a-f0-9]{40}", args.snapshot):
            parser.error("--snapshot requires a full SHA and cannot refresh")
        if git("rev-parse", "HEAD^2").strip() != args.snapshot:
            parser.error("inventory snapshot must match the second parent of the tested merge")
    tracked = subprocess.check_output(["git", "ls-files", "*.gd"], cwd=ROOT, text=True).splitlines()
    if args.snapshot:
        print("Inventory snapshot", args.snapshot, "runtime merge", git("rev-parse", "HEAD").strip())
        snapshot_files = git("ls-tree", "-r", "--name-only", args.snapshot).splitlines()
        snapshot_scripts = [name for name in snapshot_files if name.endswith(".gd")]
        for label, paths in [("added", set(tracked) - set(snapshot_scripts)),
                             ("removed", set(snapshot_scripts) - set(tracked))]:
            if paths:
                print(f"::warning::Upstream scripts {label} on merge ({len(paths)}): {sorted(paths)}")
        if git("diff", "--name-only", args.snapshot, "HEAD", "--", "docs/migration/coverage.tsv"):
            print("::warning::Upstream coverage changed on merge. Refresh the join on base synchronization.")
        tracked = snapshot_scripts
    sources = defaultdict(list)
    for row in rows(DOCS / "coverage.tsv", args.snapshot):
        if row["target"].endswith(".gd"):
            sources[row["target"]].append(row["source"])

    data = list(rows(TABLE, args.snapshot))
    scripts = [row["script"] for row in data]
    if sorted(scripts) != sorted(tracked):
        raise SystemExit(f"Check duplicate paths or assign destinations for {set(scripts) ^ set(tracked)}")
    if missing := sources.keys() - set(scripts):
        raise SystemExit(f"Missing coverage targets: {missing}")

    for row in data:
        script = row["script"]
        if row["state"] not in STATES or (row["state"] != "TODO" and row["evidence"] in ("", "-")):
            raise SystemExit(f"Check state and evidence: {script}")
        if row["milestone"] not in [f"M{i}" for i in range(1, 11)] or not row["destination"]:
            raise SystemExit(f"Check milestone and destination: {script}")
        links = "|".join(sorted(sources.get(script, ()))) or "-"
        if not args.refresh and row["unity_sources"] != links:
            raise SystemExit(f"Coverage changed for {script}, review then run --refresh")
        row["unity_sources"] = links

    if args.refresh:
        with TABLE.open("w", encoding="utf-8", newline="") as stream:
            writer = csv.DictWriter(stream, fieldnames=FIELDS, delimiter="\t", lineterminator="\n")
            writer.writeheader()
            writer.writerows(data)
    print(f"{len(data)} scripts, {len(sources)} direct targets, {sum(map(len, sources.values()))} Unity links")
    print(dict(Counter(row["state"] for row in data)))


if __name__ == "__main__":
    main()
