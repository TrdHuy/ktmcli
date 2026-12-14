#!/usr/bin/env bash
set -euo pipefail
mkdir -p out/ios
xcodebuild -version
"$G" --headless --path "${FIELD_PROJECT:-client}" --export-release iOS "$PWD/out/ios/Village.ipa"
device=$(xcrun simctl list devices available -j | python3 -c '
import json,sys
devices=json.load(sys.stdin)["devices"]
preferred="iOS-"+sys.argv[1].split(".")[0]+"-"
print(next(d["udid"] for runtime in sorted(devices,key=lambda name:(preferred in name,name),reverse=True) if ".iOS-" in runtime
           for d in devices[runtime] if d["name"].startswith("iPhone")))
' "$(xcrun --sdk iphonesimulator --show-sdk-version)")
xcrun simctl list devices available | grep -F "$device"
# The generated project defaults to device-only arm64 before destination discovery.
sed -i '' 's/ARCHS = "arm64";/ARCHS = "x86_64";/g' out/ios/Village.xcodeproj/project.pbxproj
xcodebuild -project out/ios/Village.xcodeproj -scheme Village -configuration Release \
  -sdk iphonesimulator -destination "generic/platform=iOS Simulator" \
  -derivedDataPath "$PWD/out/derived" ARCHS=x86_64 ONLY_ACTIVE_ARCH=NO CODE_SIGNING_ALLOWED=NO build >out/xcode.log 2>&1 || {
    tail -80 out/xcode.log
    exit 1
  }
app="$PWD/out/derived/Build/Products/Release-iphonesimulator/Village.app"
codesign --force --sign - "$app"
ditto -c -k --keepParent "$app" out/simulator.zip
shasum -a 256 out/simulator.zip >out/SHA256SUMS
xcrun simctl bootstatus "$device" -b
python3 scripts/serve.py >out/requests.log 2>&1 &
server=$!
trap 'kill "$server" 2>/dev/null || true' EXIT
for i in {1..450}; do
  if grep -q LISTENING out/requests.log; then break; fi
  sleep 0.1
done
kill -0 "$server"
grep -q LISTENING out/requests.log
xcrun simctl install "$device" "$app"
container=$(xcrun simctl get_app_container "$device" org.wayfarerlab.audit data)
xcrun simctl launch --stdout="$PWD/out/launch.log" --stderr="$PWD/out/stderr.log" "$device" org.wayfarerlab.audit
for i in {1..100}; do
  if find "$container" -name scene-ready.txt -type f -exec grep -lFx VILLAGE_READY {} + | grep -q .; then
    xcrun simctl io "$device" screenshot out/iphone.png
    xcrun simctl terminate "$device" org.wayfarerlab.audit
    cat out/requests.log | tee -a out/check.log
    echo VILLAGE_READY
    exit 0
  fi
  sleep 1
done
xcrun simctl io "$device" screenshot out/timeout.png || true
cat out/launch.log out/stderr.log
exit 1
