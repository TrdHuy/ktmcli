#!/usr/bin/env bash
# Disposable x86_64 CI emulator only.
set -euo pipefail
[[ ${GITHUB_ACTIONS:-} == true && $(adb shell getprop ro.kernel.qemu | tr -d '\r') == 1 ]]
adb install out/core/android/signed.apk
adb shell am start -n org.wayfarerlab.coreprobe.m3/com.godot.game.GodotAppLauncher
timeout 90s adb logcat -m 1 -e 'KTMCORE_PASS api=1 platform=Android arch=x86_64' | tee out/core/launch.log
grep -F 'KTMCORE_PASS api=1 platform=Android arch=x86_64' out/core/launch.log
