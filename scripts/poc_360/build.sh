#!/usr/bin/env bash
# Dựng APK benchmark của POC #360 từ một bản chép tạm của client. Không sửa client/ và không đè game.
# build.sh <gói dữ liệu: có data/ và data46/> <thư mục libktmbridge đã build> <thư mục ra> [linux|android]
set -euo pipefail
: "${G:?Đặt G trỏ tới Godot editor}"
root="$(cd "$(dirname "$0")/../.." && pwd)"
data=$(realpath "$1") lib=$(realpath "$2") out=$(realpath -m "$3") target=${4:-android}
mkdir -p "$out"
stage=$(mktemp -d "$out/stage.XXXXXXXX")
tar -C "$root/client" --exclude=.godot -cf - . | tar -C "$stage" -xf -
cp "$lib"/libktmbridge.linux.x86_64.so "$lib"/libktmbridge.android.arm64.so "$stage/src/infra/platform/ktmcore/"
mkdir "$stage/poc_360"
cp "$root"/scripts/poc_360/{pack,mesh_stage,bench,sequence}.gd "$root"/scripts/poc_360/{bench,sequence}.tscn "$stage/poc_360/"
cp -rL "$data/data" "$data/data46" "$stage/poc_360/"
cd "$stage"
sed -i 's|^run/main_scene=.*|run/main_scene="res://poc_360/bench.tscn"|; s|^\[display\]|[display]\nwindow/vsync/vsync_mode=0\nwindow/energy_saving/keep_screen_on=true|' project.godot
sed -i '0,/^include_filter=.*/s||include_filter="poc_360/data/*,poc_360/data46/*"|; s|^architectures/x86_64=true|architectures/x86_64=false|; s|synclab.wayfarer|synclab.wayfarer.bench|' export_presets.cfg
grep -qx 'run/main_scene="res://poc_360/bench.tscn"' project.godot
grep -qx 'package/unique_name="synclab.wayfarer.bench"' export_presets.cfg
"$G" --headless --path "$stage" --import
if [[ $target == android ]]; then
  : "${GODOT_ANDROID_KEYSTORE_RELEASE_PATH:?Dùng khóa QA có sẵn}"
  "$G" --headless --path "$stage" --export-release Android "$out/poc360.apk"
  sha256sum "$out/poc360.apk" | tee "$out/SHA256SUMS"
fi
echo "$stage" > "$out/stage.txt"
