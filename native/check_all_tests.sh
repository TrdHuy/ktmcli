#!/usr/bin/env bash
# Run every scripts/test_*.gd on the client and fail on any SCRIPT ERROR or
# KTM_* report. Godot prints PASS and exits 0 even when an assertion fails,
# so this sweep is the place where those errors surface.
# Usage: G=/path/to/godot bash native/check_all_tests.sh [jobs]
set -euo pipefail
cd "$(dirname "$0")/.."
: "${G:?set G to the Godot binary}"
jobs=${1:-6}
python3 native/baseline.py
# These need command-line arguments, stdin, fixtures under out/regions,
# Windows vectors or a web build, and are run by their own harnesses.
SKIP=" browser_index client_baseline components elements gateway_peer headless_journey legacy_paths probe_reload
 resource_request resource_zip runtime_boundaries saved_account scene_pools spells startup_image wave_files
 web_journey web_storage web_transport win32_pack windows_vectors "
# The prepared private catalog is absent on CI.
if [[ ! -f out/http/v2/world.zip ]]; then
    SKIP+=" core_item_details world_pack "
    echo "SKIP test_core_item_details test_world_pack: no out/http/v2/world.zip"
fi
SKIP=" $(echo $SKIP) "
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
export G out
for f in scripts/test_*.gd; do
    n=$(basename "$f" .gd)
    [[ $SKIP == *" ${n#test_} "* ]] || echo "$f"
done | xargs -P "$jobs" -I{} bash -c '
    n=$(basename {} .gd)
    timeout 300 "$G" --headless --path client --quit-after 6000 --script "$PWD/{}" > "$out/$n.log" 2>&1 </dev/null || true
    errors=$(grep -cE "SCRIPT ERROR|Parse Error|KTM_[A-Z_]+ (mismatch|invalid|missing)" "$out/$n.log" || true)
    grep -qE "PASS|VERIFIED" "$out/$n.log" || errors=$((errors+1))
    echo "$n $errors"
' > "$out/summary.txt"
echo "$(wc -l < "$out/summary.txt") tests"
grep -h '^SKIP' "$out"/*.log || true
failed=$(awk '$2!=0 {print $1}' "$out/summary.txt" | sort)
if [[ -n $failed ]]; then
    for name in $failed; do
        echo "FAIL $name"
        grep -E "SCRIPT ERROR|KTM_[A-Z_]+ (mismatch|invalid|missing)" -A1 "$out/$name.log" | head -${LINES_PER_TEST:-6}
    done
    exit 1
fi
echo "PASS all client tests"
