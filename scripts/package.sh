#!/usr/bin/env bash
# Build once. Device tests consume the resulting APK and never call the exporter.
set -euo pipefail
: "${G:?Set G to the Godot editor}" "${ANDROID_HOME:?Set ANDROID_HOME}"
for abi in arm64 x86_64; do
  [[ -f client/src/infra/platform/ktmcore/libktmbridge.android.$abi.so ]] || { echo "Run native/build.sh android first" >&2; exit 2; }
done
mkdir -p out
cleanup=()
trap 'for step in "${cleanup[@]}"; do eval "$step"; done' EXIT
if [[ -z "${GODOT_ANDROID_KEYSTORE_RELEASE_PATH:-}" ]]; then
  signing=$(mktemp -d)
  cleanup+=('rm -f "$signing/local.keystore"; rmdir "$signing"')
  export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$signing/local.keystore"
  export GODOT_ANDROID_KEYSTORE_RELEASE_USER=qa
  GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=$(openssl rand -hex 20)
  export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD
  keytool -genkeypair -alias qa -dname CN=Wayfarer -keyalg RSA -keysize 2048 \
    -validity 365 -keystore "$GODOT_ANDROID_KEYSTORE_RELEASE_PATH" \
    -storepass:env GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD
fi
: "${GODOT_ANDROID_KEYSTORE_RELEASE_USER:?Set signing alias}" "${GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD:?Set signing password}"
# Everything appended to project.godot below lives in this export only.
commit=$(git rev-parse HEAD)
cp client/project.godot out/project.godot.package
cleanup+=('mv -f out/project.godot.package client/project.godot')
# The login screen and the settings panel show this build name. See client/src/ui/build_name.gd.
python3 scripts/release/release.py stamp --source-sha "$commit" >> client/project.godot
# KTM_ORIGIN bakes the single entry URL into this export only, for example
# http://192.168.1.175:42980/ for LAN QA or an HTTPS origin for production.
# Without it the APK keeps the local test origin used through adb reverse.
if [[ -n "${KTM_ORIGIN:-}" ]]; then
  plain='^https?://[][A-Za-z0-9.:-]+(/[A-Za-z0-9._~/-]*)?$'
  [[ "$KTM_ORIGIN" =~ $plain ]] || { echo "KTM_ORIGIN is not a plain http(s) URL" >&2; exit 2; }
  printf '\n[ktm_endpoint]\n\norigin="%s"\n' "$KTM_ORIGIN" >> client/project.godot
fi
"$G" --headless --path client --export-release Android "$PWD/out/field.apk"
"$ANDROID_HOME/build-tools/36.1.0/apksigner" verify out/field.apk
shasum -a 256 out/field.apk | tee out/SHA256SUMS
