#!/usr/bin/env bash
# Run every scripts/test_*.gd in compare and native mode and fail on any
# SCRIPT ERROR or KTM_* mismatch. Tests outside check_runtime.sh still print
# PASS and exit 0 when an assertion fails, so this sweep is the only place
# their errors surface. Usage: G=/path/to/godot bash native/check_all_tests.sh [jobs]
set -euo pipefail
cd "$(dirname "$0")/.."
: "${G:?set G to the Godot binary}"
jobs=${1:-6}
# These need command-line arguments, stdin, fixtures under out/regions,
# Windows vectors or a web build, and are run by their own harnesses.
SKIP=" browser_index client_baseline components elements gateway_peer headless_journey legacy_paths probe_reload
 resource_request resource_zip runtime_boundaries saved_account scene_pools spells startup_image wave_files
 web_journey web_storage web_transport win32_pack windows_vectors "
SKIP=" $(echo $SKIP) "
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
export G out
for mode in compare native; do
    export mode
    python3 native/runtime.py "$mode" bash -c '
        for f in scripts/test_*.gd; do
            n=$(basename "$f" .gd); n=${n#test_}
            [[ "'"$SKIP"'" == *" $n "* ]] || echo "$f"
        done | xargs -P '"$jobs"' -I{} bash -c '"'"'
            n=$(basename {} .gd)
            timeout 300 "$G" --headless --path client --quit-after 6000 --script "$PWD/{}" > "$out/$mode-$n.log" 2>&1 || true
            echo "$mode $n $(grep -cE "SCRIPT ERROR|mismatch" "$out/$mode-$n.log" || true)"
        '"'"''
done > "$out/summary.txt"
failed=$(awk '$3!=0' "$out/summary.txt" | sort)
echo "$(wc -l < "$out/summary.txt") runs"
if [[ -n $failed ]]; then
    echo "$failed"
    for row in $(awk '$3!=0 {print $1"-"$2}' "$out/summary.txt"); do
        grep -E "SCRIPT ERROR|mismatch" -A1 "$out/$row.log" | head -6
    done
    exit 1
fi
echo "PASS all tests in compare and native"
