#!/usr/bin/env bash
# Sign only the isolated probe with a throwaway key.
set -euo pipefail
cd "$(dirname "$0")/../out/core/android"
tools="${ANDROID_HOME:?}/build-tools/36.1.0"
"$tools/aapt" dump badging probe.apk >manifest.txt
grep "^package: name='org.wayfarerlab.coreprobe.m3'" manifest.txt
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
export PROBE_PASSWORD="$(openssl rand -hex 20)"
keytool -genkeypair -alias probe -dname CN=Probe -keyalg RSA -keysize 2048 \
    -validity 7 -keystore "$temp/probe.ks" -storepass:env PROBE_PASSWORD
"$tools/zipalign" -f -P 16 4 probe.apk "$temp/aligned.apk"
"$tools/apksigner" sign --ks "$temp/probe.ks" --ks-pass env:PROBE_PASSWORD \
    --out signed.apk "$temp/aligned.apk"
"$tools/apksigner" verify signed.apk
sha256sum signed.apk
