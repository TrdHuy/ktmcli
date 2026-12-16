#!/usr/bin/env bash
set -euo pipefail
export PATH="$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/emulator:$ANDROID_HOME/platform-tools:$PATH"
export ANDROID_AVD_HOME="$RUNNER_TEMP/avd"
mkdir -p "$ANDROID_AVD_HOME"
system='system-images;android-30;google_apis;x86_64'
sdkmanager "$system" emulator
echo no | avdmanager create avd -d pixel_2 -n preview -k "$system" -p "$ANDROID_AVD_HOME/preview.avd"
# android_touch.py maps raw touch events from a portrait 1080x1920 panel.
grep -Eq '^hw.lcd.width[[:space:]]*=[[:space:]]*1080$' "$ANDROID_AVD_HOME/preview.avd/config.ini"
grep -Eq '^hw.lcd.height[[:space:]]*=[[:space:]]*1920$' "$ANDROID_AVD_HOME/preview.avd/config.ini"
emulator -list-avds | grep -Fx preview
emulator -avd preview -port 5554 -no-window -no-snapshot -no-audio -gpu swangle -accel on >out/emulator.log 2>&1 &
worker=$!
trap 'kill "$worker" 2>/dev/null || true' EXIT
trap 'tail -40 out/emulator.log; tail -30 out/launch.log || true' ERR
export ANDROID_SERIAL=emulator-5554
timeout 90 adb wait-for-device
timeout 180 bash -c 'until adb shell getprop sys.boot_completed | grep -q 1; do sleep 2; done'
adb shell input keyevent 82
python3 scripts/serve.py >out/requests.log 2>&1 &
origin=$!
trap 'kill "$worker" "$origin" 2>/dev/null || true' EXIT
sleep 1
kill -0 "$origin"
python3 -u scripts/android_matrix.py | tee -a out/check.log
cat out/requests.log >>out/check.log
