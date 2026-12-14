#!/usr/bin/env bash
set -euo pipefail
area=$(mktemp -d "$PWD/out/field.XXXXXXXX")
python3 scripts/stage_village.py --project "$area/app" "$@"
"$G" --headless --path "$area/app" --import >"$area/import.log" 2>&1
"$G" --headless --path "$area/app" --quit-after 300 --script check.gd 2>&1 | tee "$area/check.log"
grep -q '^PASS ' "$area/check.log"
if grep -q 'ERROR:' "$area/"*.log; then exit 1; fi
echo "Field project at $area/app"
echo "$area/app" >out/field-project.txt
if [[ -n "${GITHUB_ENV:-}" ]]; then
  echo "FIELD_PROJECT=$area/app" >> "$GITHUB_ENV"
fi
