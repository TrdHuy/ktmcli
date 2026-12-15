#!/usr/bin/env bash
# Make a signed QA build without touching the normal preset or release artifact.
set -euo pipefail
: "${G:?Set G to the Godot editor}"
: "${GODOT_ANDROID_KEYSTORE_RELEASE_PATH:?Use the QA signing key matching the installed application}"
root="$(cd "$(dirname "$0")/.." && pwd)"
mkdir -p "$root/out"
stage="$(mktemp -d "$root/out/load-perf.XXXXXXXX")"
trap 'rm -rf -- "$stage"' EXIT
cd "$stage"
mkdir -p client
tar -C "$root/client" --exclude=.godot -cf - . | tar -C client -xf -
sed -i '/^runnable=true$/a custom_features="qa_load_perf"' client/export_presets.cfg
grep -qx 'custom_features="qa_load_perf"' client/export_presets.cfg
"$G" --headless --path client --import
bash "$root/scripts/package.sh"
mv out/field.apk "$root/out/field-perf.apk"
