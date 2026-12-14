# Wayfarer mobile field

Read [architecture v1](docs/architecture.md) and [agent instructions](AGENTS.md) first. The only source project is client. Both art sets run through the same scene, input and HTTP updater.

## Local fixture

Use Godot 4.7.2 standard and matching templates. CI pins the downloads in scripts/engine.sh. Run from the repository root with Python 3.12 and Pillow 11.3.0.

```sh
export G=/absolute/path/to/godot
python3 -m pip install pillow==11.3.0
bash scripts/verify.sh
python3 scripts/serve.py
```

Keep that last terminal open. Run `"$G" --path client` in another terminal. Drag the lower left pad and tap the lower right skill. The upper right button swaps equipment. Tap the lower center button to fetch the optional outfit. Tap the map title to toggle one and fifty actors in a timed run. The public courier is generated solely as external fixture data. Verification uses loopback ports 41980 and 28761, including a synthetic session exchange.

## Android and iOS

Use JDK 17, ANDROID_HOME, JAVA_HOME, SDK 36 and Build Tools 36.1.0. Run verification first. Packaging creates a disposable key, so use a clean emulator. The following command expects the HTTP server to be running.

```sh
RUNNER_TEMP=$(mktemp -d) bash scripts/package.sh
export ANDROID_SERIAL=emulator-5584
python3 scripts/android_matrix.py
```

The matrix installs once, forwards the HTTP port and changes the local fixture mode. CI saves checks and catalog digests in out/check.log, plus launch logs, screenshots, APK and checksum. On Intel macOS run `bash scripts/simulator.sh` after verification with the standalone server stopped. It starts its own origin and verifies a post-draw marker inside the simulator. The simulator archive is not a signed device release.

## Authorized QA overlay

Use adapter revision `5c9f5ef0c3fdbf93ea655d29144a818965bf6466` from the private handoff. scripts/stage_qa.py reads only three source files from that commit. It adjusts their paths and removes an unused disconnect signal. Use a fresh destination. Keep the private art directory, optional three-action outfit ZIP and credentials outside this checkout.

```sh
python3 scripts/stage_qa.py "$ADAPTER_REPO"
python3 scripts/boundaries.py out/qa/client
python3 scripts/fixture.py --art "$QA_ART" --outfit "$QA_OUTFIT" --dest out/qa/http
"$G" --headless --path out/qa/client --import
FIELD_PROJECT="$PWD/out/qa/client" RUNNER_TEMP=$(mktemp -d) bash scripts/package.sh
mv out/courier.apk out/qa/field.apk
python3 scripts/serve.py out/qa/http
```

Save public artifacts before QA packaging. Install the resulting org.wayfarerlab.fieldqa build and forward tcp:41980 to the host origin. For the optional account test also forward ports 41970 and 41911 to the isolated QA SDK and game tunnel described in the private handoff. Enter the single-role test account on device. No private overlay, credentials, server addresses beyond loopback or proprietary packs go into hosted artifacts. Never use production. Keep QA and public cache identities separate.

For a second independent input check, use a disposable API 30 AVD on emulator-5584 at 1080×1920 with landscape rotation 1. Start a fresh session with default gear and wait for the map. Run `python3 scripts/android_touch.py out/public audit` or `python3 scripts/android_touch.py out/private fieldqa`. The script drives Android emulator multitouch slots. Confirm the captured poses manually against the trace. Run this separately from the hosted matrix, which also uses viewport injection in the headless suite.
