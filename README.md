# Wayfarer Lab

A small Godot mobile playground. Guide a mechanical courier with the left pad, tap **Pulse** with a second finger, and switch between one and fifty couriers with the upper-right control.

## Run locally

Use Godot 4.7.2 standard, Python 3.12 and Pillow. Run these commands at the repository root.

```sh
python3 -m pip install pillow==11.3.0
export G=/absolute/path/to/godot
bash scripts/verify.sh
"$G" --path app
```

The verification script paints seven independent layers for three animations, eight headings and eight frames per heading. The manifest keeps frame rectangles, draw order, anchors and timing. Generated atlases stay out of Git. Run the script before opening the editor.

Headless tests inject touchscreen events through the viewport. A separate loopback test uses TCP port 28761 and a length-prefixed JSON exchange with a synthetic roster. It requires no accounts or external game services. The interactive field is offline.

## Mobile builds

Install the matching export templates. For Android, set ANDROID_HOME and JAVA_HOME, install JDK 17, Android SDK 36 and Build Tools 36.1.0. Run the verification script first.

```sh
RUNNER_TEMP=$(mktemp -d) bash scripts/package.sh
adb install out/courier.apk
```

Each APK uses a fresh test signing key. Uninstall earlier test builds before installing a new build. The Android workflow starts an API 30 x86_64 emulator with hardware virtualization and software graphics.

On an Intel Mac with Xcode and an iPhone simulator runtime, run `bash scripts/simulator.sh`. The script targets the x86_64 simulator library in the pinned template. The simulator archive cannot be installed on physical phones.

The preview workflow builds on hosted runners, checks for the first scene initialization marker, and captures a screenshot. The frame delta samples printed every 300 frames are diagnostics only.
