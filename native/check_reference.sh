#!/usr/bin/env bash
# Run the C# reference comparisons (scripts/compare_reference.py) on the game,
# which calls ktmcore. Needs G, dotnet on PATH, the packages in
# scripts/requirements.txt and INPUT_ROOT holding the pinned Client,
# ClientResources and Extension checkouts (see scripts/inputs.py).
# Usage: G=/path/to/godot INPUT_ROOT=/path bash native/check_reference.sh
set -euo pipefail
cd "$(dirname "$0")/.."
: "${G:?set G to the Godot binary}"
log=$(mktemp)
trap 'rm -f "$log"' EXIT
if ! python3 -u scripts/compare_reference.py >"$log" 2>&1; then
    tail -40 "$log"
    echo "FAIL reference"
    exit 1
fi
echo "PASS reference $(grep -c '^PASS' "$log") checks"
