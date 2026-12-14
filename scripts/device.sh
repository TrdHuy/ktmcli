#!/usr/bin/env bash
set -euo pipefail
export PATH="$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/emulator:$ANDROID_HOME/platform-tools:$PATH"
export ANDROID_AVD_HOME="$RUNNER_TEMP/avd"
mkdir -p "$ANDROID_AVD_HOME"
system='system-images;android-30;google_apis;x86_64'
sdkmanager "$system" emulator
echo no | avdmanager create avd -n preview -k "$system" -p "$ANDROID_AVD_HOME/preview.avd"
emulator -list-avds | grep -Fx preview
emulator -avd preview -port 5554 -no-window -no-snapshot -no-audio -gpu swangle -accel on >out/emulator.log 2>&1 &
worker=$!
trap 'kill "$worker" 2>/dev/null || true' EXIT
trap 'tail -40 out/emulator.log; tail -30 out/launch.log || true' ERR
export ANDROID_SERIAL=emulator-5554
timeout 90 adb wait-for-device
timeout 180 bash -c 'until adb shell getprop sys.boot_completed | grep -q 1; do sleep 2; done'
adb shell input keyevent 82
adb install --no-incremental out/courier.apk
adb shell monkey -p org.wayfarerlab.preview 1
for attempt in {1..60}; do
  adb logcat -d -s godot >out/launch.log
  if grep FIELD_READY out/launch.log; then
    sleep 3
    adb shell pidof org.wayfarerlab.preview
    adb exec-out screencap -p >out/android.png
    exit 0
  fi
  sleep 1
done
cat out/launch.log
exit 1
