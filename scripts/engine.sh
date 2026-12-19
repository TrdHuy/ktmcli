#!/usr/bin/env bash
set -euo pipefail
dest="${RUNNER_TEMP:?}/godot"
mkdir -p "$dest"
cd "$dest"
case "$(uname -s)-$(uname -m)" in
  Linux-x86_64)
    platform=linux.x86_64
    digest=cadd3204e728a35d3f13adb7fd0d7902636b79f6b95c40c265eb73b6c35329e4
    target=android_release.apk
    if [[ ${CORE_TARGET:-} == android ]]; then extra=templates/android_source.zip; fi
    if [[ ${CORE_TARGET:-} == web ]]; then target=web_dlink_nothreads_release.zip; fi
    ;;
  Darwin-x86_64|Darwin-arm64)
    platform=macos.universal
    digest=c58a24e31d720be9d62f60cb5627c4e695fb72f21b0cfe1bc9ccaa9a3b3ba63e
    target=ios.zip
    ;;
  *) exit 1;;
esac
download() {
  local file="Godot_v4.7.2-stable_$1"
  curl --retry 3 --retry-all-errors --connect-timeout 30 -fsSL "https://github.com/godotengine/godot/releases/download/4.7.2-stable/$file" -o "$file"
  echo "$2  $file" | shasum -a 256 -c -
}
download "$platform.zip" "$digest"
download export_templates.tpz f298490b8d44d934be425a5a65a51bf15f422428b229a06a6e11d9ffea248011
unzip -q "Godot_v4.7.2-stable_$platform.zip"
if [[ "$target" == ios.zip ]]; then
  engine="$dest/Godot.app/Contents/MacOS/Godot"
  data="$HOME/Library/Application Support/Godot"
else
  engine="$dest/Godot_v4.7.2-stable_$platform"
  data="$HOME/.local/share/godot"
fi
mkdir -p "$data/export_templates/4.7.2.stable"
unzip -jq Godot_v4.7.2-stable_export_templates.tpz "templates/$target" ${extra:-} templates/version.txt -d "$data/export_templates/4.7.2.stable"
echo "G=$engine" >> "$GITHUB_ENV"
"$engine" --version
