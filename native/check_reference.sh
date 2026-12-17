#!/usr/bin/env bash
# Run the C# reference comparisons (scripts/compare_reference.py) with every
# ktmcore area in compare and then in native mode. Needs G, dotnet on PATH,
# the packages in scripts/requirements.txt and INPUT_ROOT holding the pinned
# Client, ClientResources and Extension checkouts (see scripts/inputs.py).
# Usage: G=/path/to/godot INPUT_ROOT=/path bash native/check_reference.sh [compare|native ...]
set -euo pipefail
cd "$(dirname "$0")/.."
: "${G:?set G to the Godot binary}"
modes=("$@")
(( ${#modes[@]} )) || modes=(compare native)
log=$(mktemp)
trap 'rm -f "$log"' EXIT
for mode in "${modes[@]}"; do
    if ! python3 native/runtime.py "$mode" python3 -u scripts/compare_reference.py >"$log" 2>&1; then
        tail -40 "$log"
        echo "FAIL reference $mode"
        exit 1
    fi
    echo "PASS reference $mode $(grep -c '^PASS' "$log") checks"
done
