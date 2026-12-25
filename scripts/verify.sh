#!/usr/bin/env bash
set -euo pipefail
mkdir -p out
export FIELD_PROJECT="$PWD/client"
if [[ -n "${GITHUB_ENV:-}" ]]; then
  echo "FIELD_PROJECT=$FIELD_PROJECT" >> "$GITHUB_ENV"
fi
python3 scripts/fixture.py | tee out/check.log
python3 scripts/test_sprite_image.py | tee -a out/check.log
python3 scripts/test_tooltip_probe.py | tee -a out/check.log
python3 scripts/test_unity_prefab.py 2>&1 | tee -a out/check.log
python3 scripts/test_architecture_gate.py
python3 scripts/architecture_gate.py | tee -a out/check.log
"$G" --headless --path client --import 2>&1 | tee out/import.log
python3 scripts/test_resource_zip.py --startup-only --godot "$G" | tee -a out/check.log
"$G" --headless --path client --script "$PWD/scripts/test_elements.gd" -- "$PWD/out/http/v2/world.zip" 2>&1 | tee -a out/check.log
grep -q '^PASS five elements' out/check.log
"$G" --headless --path client --script "$PWD/scripts/test_role_shadows.gd" -- "$PWD/out/http/v2/world.zip" 2>&1 | tee -a out/check.log
grep -q '^PASS shadow sprites' out/check.log
python3 scripts/test_world.py | tee -a out/check.log
python3 scripts/compare_reference.py | tee -a out/check.log
python3 scripts/serve.py >out/requests.log 2>&1 &
content=$!
python3 scripts/loopback.py >out/server.log 2>&1 &
server=$!
cleanup() {
  kill "$content" "$server" 2>/dev/null || true
  cat out/requests.log out/server.log | tee -a out/check.log
}
trap cleanup EXIT
for i in {1..450}; do
  if grep -q LISTENING out/requests.log && grep -q LISTENING out/server.log; then break; fi
  sleep 0.1
done
kill -0 "$content" "$server"
grep -q LISTENING out/requests.log
grep -q LISTENING out/server.log
curl --noproxy "*" --fail --silent --show-error --max-time 10 http://127.0.0.1:41980/catalog.json >/dev/null
echo "Origin probe complete"
"$G" --headless --path client --max-fps 120 --quit-after 15000 --script "$PWD/scripts/loopback_check.gd" 2>&1 | tee -a out/check.log
grep -q '^PASS framing' out/check.log
"$G" --headless --path client --max-fps 120 --quit-after 15000 --script "$PWD/scripts/client_field.gd" 2>&1 | tee -a out/check.log
grep -q '^PASS live HTTP assets' out/check.log
for test in flow_rules foundation_checks login_checks chat_checks social_checks guild_checks population_checks world_checks combat_checks effects_checks character_checks crafting_checks trade_checks bag_checks events_checks interface_checks; do
  "$G" --headless --path client --quit-after 6000 --script "$PWD/scripts/test_$test.gd" 2>&1 | tee -a out/check.log
done
grep -q '^PASS session rules' out/check.log
[[ $(grep -c '^PASS test_.*_checks' out/check.log) == 15 ]]
if grep -q 'ERROR:' out/check.log out/import.log; then exit 1; fi
wait "$server"
