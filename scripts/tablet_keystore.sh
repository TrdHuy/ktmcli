#!/usr/bin/env bash
# Run client/src/infra/platform/android_secret.gd against the real Android Keystore
# in a separate throwaway application. The installed client is not touched.
set -euo pipefail
: "${G:?Set G to the Godot editor}" "${SERIAL:?Set SERIAL to the adb device}"
: "${GODOT_ANDROID_KEYSTORE_RELEASE_PATH:?}" "${GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD:?}"
here=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
package=org.wayfarerlab.probe
trap 'adb -s "$SERIAL" uninstall "$package" >/dev/null 2>&1 || true; rm -rf "$work"' EXIT
cp "$here/client/src/infra/platform/android_secret.gd" "$work/"
sed "s/synclab.wayfarer/$package/" "$here/client/export_presets.cfg" > "$work/export_presets.cfg"
cat > "$work/project.godot" <<'P'
config_version=5
[application]
config/name="probe"
run/main_scene="res://main.tscn"
[rendering]
textures/vram_compression/import_etc2_astc=true
P
cat > "$work/main.tscn" <<'P'
[gd_scene load_steps=2 format=3]
[ext_resource type="Script" path="res://main.gd" id="1"]
[node name="Main" type="Node"]
script = ExtResource("1")
P
cat > "$work/main.gd" <<'P'
extends Node
const Secret = preload("res://android_secret.gd")
func _ready():
	Secret.forget()
	var plain := "xin chào probe".to_utf8_buffer()
	var results := {"available":Secret.available(),"no_key":Secret.open(plain+plain+plain).is_empty()}
	var one := Secret.seal(plain)
	var two := Secret.seal(plain)
	results.sealed = one.size()==plain.size()+28 and one!=two
	results.opened = Secret.open(one)==plain and Secret.open(two)==plain
	one[20] ^= 1
	results.tampered = Secret.open(one).is_empty()
	Secret.forget()
	results.forgotten = Secret.open(two).is_empty()
	print("KEYSTORE ","PASS" if results.values().all(func(v): return v) else "FAIL"," ",results)
P
"$G" --headless --path "$work" --import >/dev/null 2>&1 || true
"$G" --headless --path "$work" --export-release Android "$work/probe.apk" >"$work/log" 2>&1 || { cat "$work/log"; exit 1; }
adb -s "$SERIAL" install -r "$work/probe.apk" >/dev/null
adb -s "$SERIAL" logcat -c
adb -s "$SERIAL" shell am start -n "$package/com.godot.game.GodotAppLauncher" >/dev/null
for _ in $(seq 20); do
  line=$(adb -s "$SERIAL" logcat -d -s godot:I | grep -m1 KEYSTORE || true)
  [[ -n "$line" ]] && break
  sleep 1
done
echo "${line:-KEYSTORE no result}"
[[ "$line" == *"KEYSTORE PASS"* ]]
