"""Check the M0 path inventory and exact Unity coverage join."""
import argparse
import csv
import subprocess
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DOCS = ROOT / "docs/migration"
TABLE = DOCS / "core.tsv"
FIELDS = ("script", "milestone", "destination", "state", "evidence", "unity_sources")
STATES = ("TODO", "PORTING", "PARITY_PASS", "INTEGRATED", "VERIFIED")


def rows(path):
    with path.open(encoding="utf-8", newline="") as stream:
        yield from csv.DictReader(stream, delimiter="\t")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--refresh", action="store_true", help="update Unity links only")
    args = parser.parse_args()
    tracked = subprocess.check_output(["git", "ls-files", "*.gd"], cwd=ROOT, text=True).splitlines()
    sources = defaultdict(list)
    for row in rows(DOCS / "coverage.tsv"):
        if row["target"].endswith(".gd"):
            sources[row["target"]].append(row["source"])

    data = list(rows(TABLE))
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
