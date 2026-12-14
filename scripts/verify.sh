#!/usr/bin/env bash
set -euo pipefail
mkdir -p out
python3 scripts/paint.py
"$G" --headless --path app --import
"$G" --headless --path app --quit-after 300 --script check.gd 2>&1 | tee out/check.log
grep -q '^PASS ' out/check.log
if grep -q 'ERROR:' out/check.log; then exit 1; fi
python3 scripts/loopback.py >out/server.log &
server=$!
trap 'kill "$server" 2>/dev/null || true' EXIT
for _ in {1..60}; do
  grep -q LISTENING out/server.log && break
  sleep 0.1
done
"$G" --headless --path app --script probe.gd
wait "$server"
trap - EXIT
bash scripts/check_village.sh
