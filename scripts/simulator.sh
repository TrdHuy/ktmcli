#!/usr/bin/env bash
set -euo pipefail
mkdir -p out/ios
xcodebuild -version
"$G" --headless --path app --export-release iOS
device=$(xcrun simctl list devices available -j | python3 -c '
import json,sys
devices=json.load(sys.stdin)["devices"]
preferred="iOS-"+sys.argv[1].split(".")[0]+"-"
print(next(d["udid"] for runtime in sorted(devices,key=lambda name:(preferred in name,name),reverse=True) if ".iOS-" in runtime
           for d in devices[runtime] if d["name"].startswith("iPhone")))
' "$(xcrun --sdk iphonesimulator --show-sdk-version)")
xcrun simctl list devices available | grep -F "$device"
# The generated project defaults to device-only arm64 before destination discovery.
sed -i '' 's/ARCHS = "arm64";/ARCHS = "x86_64";/g' out/ios/Courier.xcodeproj/project.pbxproj
xcodebuild -project out/ios/Courier.xcodeproj -scheme Courier -configuration Release \
  -sdk iphonesimulator -destination "generic/platform=iOS Simulator" \
  -derivedDataPath "$PWD/out/derived" ARCHS=x86_64 ONLY_ACTIVE_ARCH=NO CODE_SIGNING_ALLOWED=NO build >out/xcode.log 2>&1 || {
    tail -80 out/xcode.log
    exit 1
  }
app="$PWD/out/derived/Build/Products/Release-iphonesimulator/Courier.app"
codesign --force --sign - "$app"
ditto -c -k --keepParent "$app" out/simulator.zip
shasum -a 256 out/simulator.zip >out/SHA256SUMS
xcrun simctl bootstatus "$device" -b
xcrun simctl install "$device" "$app"
xcrun simctl launch --console "$device" org.wayfarerlab.preview >out/launch.log 2>&1 &
pid=$!
for i in {1..60}; do
  if grep -q FIELD_READY out/launch.log; then
    sleep 3
    kill -0 "$pid"
    grep FIELD_READY out/launch.log
    xcrun simctl io "$device" screenshot out/iphone.png
    xcrun simctl terminate "$device" org.wayfarerlab.preview
    exit 0
  fi
  kill -0 "$pid" || break
  sleep 1
done
cat out/launch.log
exit 1
