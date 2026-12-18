#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../out/core/ios"
device=$(xcrun simctl list devices available -j | python3 -c '
import json,sys
devices=json.load(sys.stdin)["devices"]
preferred="iOS-"+sys.argv[1].split(".")[0]+"-"
print(next(d["udid"] for runtime in sorted(devices,key=lambda name:(preferred in name,name),reverse=True) if ".iOS-" in runtime
           for d in devices[runtime] if d["name"].startswith("iPhone")))
' "$(xcrun --sdk iphonesimulator --show-sdk-version)")
arch=$(uname -m)
sed -i '' "s/ARCHS = \"arm64\";/ARCHS = \"$arch\";/g" Probe.xcodeproj/project.pbxproj
xcodebuild -project Probe.xcodeproj -scheme Probe -configuration Release \
    -sdk iphonesimulator -destination "generic/platform=iOS Simulator" \
    -derivedDataPath "$PWD/derived" ARCHS="$arch" ONLY_ACTIVE_ARCH=NO CODE_SIGNING_ALLOWED=NO build >xcode.log 2>&1 || {
    grep -A16 -E 'error:|Undefined symbols|ld: symbol' xcode.log | tail -40
    exit 1
}
app="$PWD/derived/Build/Products/Release-iphonesimulator/Probe.app"
codesign --force --sign - "$app"
xcrun simctl bootstatus "$device" -b
trap 'xcrun simctl shutdown "$device"' EXIT
xcrun simctl install "$device" "$app"
bundle=org.wayfarerlab.coreprobe
container=$(xcrun simctl get_app_container "$device" "$bundle" data)
xcrun simctl launch --stdout="$PWD/launch.log" --stderr="$PWD/stderr.log" "$device" "$bundle"
marker="KTMCORE_PASS api=1 platform=iOS arch=$arch"
for i in {1..120}; do
    if find "$container" -name core-ready.txt -type f -exec grep -lFx "$marker" {} + | grep -q .; then
        echo "$marker"
        xcrun simctl terminate "$device" "$bundle"
        exit 0
    fi
    sleep 1
done
tail -40 launch.log stderr.log
exit 1
