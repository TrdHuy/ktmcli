#!/usr/bin/env bash
set -euo pipefail
# Each CI build is installed on a fresh emulator.
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="${RUNNER_TEMP:?}/poc.keystore"
export GODOT_ANDROID_KEYSTORE_RELEASE_USER=qa
GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=$(openssl rand -hex 20)
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD
trap 'rm -f "$GODOT_ANDROID_KEYSTORE_RELEASE_PATH"' EXIT
keytool -genkeypair -alias qa -dname CN=Wayfarer -keyalg RSA -keysize 2048 \
  -validity 365 -keystore "$GODOT_ANDROID_KEYSTORE_RELEASE_PATH" \
  -storepass:env GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD
"$G" --headless --path "${FIELD_PROJECT:-client}" --export-release Android "$PWD/out/courier.apk"
"$ANDROID_HOME/build-tools/36.1.0/apksigner" verify out/courier.apk
shasum -a 256 out/courier.apk >out/SHA256SUMS
