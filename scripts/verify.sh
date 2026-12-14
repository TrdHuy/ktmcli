#!/usr/bin/env bash
set -euo pipefail
mkdir -p out
export FIELD_PROJECT="$PWD/client"
if [[ -n "${GITHUB_ENV:-}" ]]; then
  echo "FIELD_PROJECT=$FIELD_PROJECT" >> "$GITHUB_ENV"
fi
python3 scripts/paint.py
python3 scripts/fixture.py | tee out/check.log
python3 scripts/boundaries.py | tee -a out/check.log
"$G" --headless --path client --import 2>&1 | tee out/import.log
python3 scripts/serve.py >out/requests.log 2>&1 &
content=$!
python3 scripts/loopback.py >out/server.log 2>&1 &
server=$!
trap 'kill "$content" "$server" 2>/dev/null || true' EXIT
for i in {1..60}; do
  if grep -q LISTENING out/requests.log && grep -q LISTENING out/server.log; then break; fi
  sleep 0.1
done
kill -0 "$content" "$server"
"$G" --headless --path client --fixed-fps 60 --quit-after 4000 --script check.gd 2>&1 | tee -a out/check.log
grep -q '^PASS framing' out/check.log
if grep -q 'ERROR:' out/check.log out/import.log; then exit 1; fi
wait "$server"
cat out/requests.log >>out/check.log
