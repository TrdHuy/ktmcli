# Wayfarer Lab

The village scene supports a scrolling tiled map, depth-sorted actors, two equipment sets, touch controls and a frame-time recorder. Release builds in this repository use generated courier artwork. The village screenshots in the review use a separate local art pack. The public build contains no account credentials, live service client or external artwork.

## Build and run

Use the Godot 4.7.2 standard editor and matching export templates, Python 3.12 and Pillow 11.3.0. The workflow pins the editor and template hashes in scripts/engine.sh.

```sh
python3 -m pip install pillow==11.3.0
export G=/absolute/path/to/godot
bash scripts/verify.sh
export FIELD_PROJECT="$(cat out/field-project.txt)"
"$G" --path "$FIELD_PROJECT"
```

Verification first tests the courier scene and a synthetic TCP exchange on loopback port 28761. It then stages a fresh village project under out and feeds drag and simultaneous touch events through the viewport for eight directions and both sets. Look for three PASS lines and exit code zero.

For a local art pack use the following commands after verification. Keep the pack outside Git. Supply the same file names and metadata schema as the generated fixture in scripts/stage_village.py. Each action contains eight direction groups in clockwise order from south, with ordered atlas rectangles and offsets from the foot. Tiles use eight columns and four rows starting at the lower left. The collision grid contains 1024×1024 bytes indexed by column, with zero blocking movement.

```sh
bash scripts/check_village.sh --art /absolute/path/to/art
export FIELD_PROJECT="$(cat out/field-project.txt)"
"$G" --path "$FIELD_PROJECT"
```

Drag the lower left pad, press the lower right skill with a second finger and use the upper right control to change equipment. Tap the map title to start or cancel a diagnostic run. Each scene uses 30 seconds of warmup and three consecutive 60 second windows, first with one actor and then with fifty. BENCH lines show FPS and wall-clock frame intervals in milliseconds. Record memory and resolution separately.

## Mobile

For Android set ANDROID_HOME and JAVA_HOME with JDK 17, SDK 36 and Build Tools 36.1.0. Keep FIELD_PROJECT from the steps above.

```sh
RUNNER_TEMP=$(mktemp -d) bash scripts/package.sh
adb -s "$SERIAL" install out/courier.apk
```

The preview script generates a disposable signing key. Use a fresh emulator. Android CI boots an API 30 x86_64 emulator with software graphics and saves an image after the first rendered frame.

On Intel macOS with Xcode and an iPhone simulator installed, run `bash scripts/simulator.sh`. It exports the Xcode project and compiles on the runner. A marker written by the first frame callback is checked inside the simulator sandbox. A signed device build needs a separate team, provisioning profile and distribution certificate. The simulator archive cannot be installed on a phone.

The optional local data adapter can be staged as private/panel.gd inside the generated project. The pack reader only accepts SHA-256 digests supplied by the application and reads data from loopback port 41980. The test fixture is self-contained. Keep private projects out of public CI.
