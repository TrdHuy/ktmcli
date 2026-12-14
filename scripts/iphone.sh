#!/usr/bin/env bash
set -euo pipefail
mkdir -p out/ios
"$G" --headless --path client --import
"$G" --headless --path client --export-release iOS "$PWD/out/ios/Village.ipa"
xcodebuild -project out/ios/Village.xcodeproj -scheme Village -configuration Release \
  -sdk iphoneos -destination 'generic/platform=iOS' -derivedDataPath "$PWD/out/device" \
  ARCHS=arm64 CODE_SIGNING_ALLOWED=NO build
app=out/device/Build/Products/Release-iphoneos/Village.app
xcrun lipo "$app/Village" -verify_arch arm64
test "$(plutil -extract DTPlatformName raw "$app/Info.plist")" = iphoneos
stage=$(mktemp -d)
mkdir -p "$stage/Payload"
ditto "$app" "$stage/Payload/Village.app"
ditto -c -k --keepParent "$stage/Payload" out/Village.ipa
shasum -a 256 out/Village.ipa >out/SHA256SUMS
