#!/usr/bin/env bash
# Build once. Device tests consume the resulting APK and never call the exporter.
set -euo pipefail
: "${G:?Set G to the Godot editor}" "${ANDROID_HOME:?Set ANDROID_HOME}"
mkdir -p out
if [[ -z "${GODOT_ANDROID_KEYSTORE_RELEASE_PATH:-}" ]]; then
  signing=$(mktemp -d)
  trap 'rm -f "$signing/local.keystore"; rmdir "$signing"' EXIT
  export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$signing/local.keystore"
  export GODOT_ANDROID_KEYSTORE_RELEASE_USER=qa
  GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=$(openssl rand -hex 20)
  export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD
  keytool -genkeypair -alias qa -dname CN=Wayfarer -keyalg RSA -keysize 2048 \
    -validity 365 -keystore "$GODOT_ANDROID_KEYSTORE_RELEASE_PATH" \
    -storepass:env GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD
fi
: "${GODOT_ANDROID_KEYSTORE_RELEASE_USER:?Set signing alias}" "${GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD:?Set signing password}"
"$G" --headless --path client --export-release Android "$PWD/out/field.apk"
"$ANDROID_HOME/build-tools/36.1.0/apksigner" verify out/field.apk
shasum -a 256 out/field.apk | tee out/SHA256SUMS
