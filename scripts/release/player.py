#!/usr/bin/env python3
"""Build one player for the committed version and record the identity of the package."""
import argparse
import base64
from contextlib import contextmanager
import json
import os
from pathlib import Path
import plistlib
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile

from release import FILES, ROOT, SETTINGS, read_version, sha256

CONFIG = json.loads((ROOT / "scripts/release/config.json").read_text())
ORIGIN = re.compile(r"https?://[A-Za-z0-9.:\[\]-]+(/[A-Za-z0-9._~/-]*)?")


def run(*command, **options):
    subprocess.run([str(item) for item in command], cwd=ROOT, check=True, **options)


@contextmanager
def baked(origin):
    """Write the server origin into the project for this export only."""
    if not ORIGIN.fullmatch(origin):
        raise ValueError("The origin is not a plain http(s) URL")
    project = ROOT / "client/project.godot"
    original = project.read_bytes()
    project.write_bytes(original + f'\n[ktm_endpoint]\n\norigin="{origin}"\n'.encode())
    try:
        yield
    finally:
        project.write_bytes(original)


def android(output, work, version, code, signed):
    env = {key: value for key, value in os.environ.items()
           if not key.startswith(("RELEASE_KEYSTORE", "GODOT_ANDROID_KEYSTORE", "KTM_ORIGIN"))}
    if signed:
        encoded, password = os.environ.get("RELEASE_KEYSTORE_B64"), os.environ.get("RELEASE_KEYSTORE_PASS")
        if not encoded or not password:
            raise ValueError("The release signing secrets are missing")
        keystore = work / "release.keystore"
        keystore.touch(0o600)
        keystore.write_bytes(base64.b64decode(encoded))
        env.update(GODOT_ANDROID_KEYSTORE_RELEASE_PATH=str(keystore),
                   GODOT_ANDROID_KEYSTORE_RELEASE_USER=os.environ.get("RELEASE_KEYSTORE_ALIAS") or "wayfarer",
                   GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=password)
    run(os.environ["G"], "--headless", "--path", "client", "--import", env=env)
    run("bash", "scripts/package.sh", env=env)
    apk = ROOT / "out/field.apk"
    tools = Path(os.environ["ANDROID_HOME"]) / "build-tools/36.1.0"
    badging = subprocess.check_output([tools / "aapt", "dump", "badging", apk], text=True)
    package = next(line for line in badging.splitlines() if line.startswith("package:"))
    for field in (f"name='{CONFIG['application_id']}'", f"versionCode='{code}'", f"versionName='{version}'"):
        if field not in package:
            raise ValueError(f"The APK does not carry {field}: {package}")
    if not {"arm64-v8a", "x86_64"} <= set(re.findall(r"'([^']+)'", badging.split("native-code:")[1].splitlines()[0])):
        raise ValueError("The APK misses a processor architecture")
    certificates = re.findall(r"certificate SHA-256 digest: ([0-9a-f]{64})", subprocess.check_output(
        [tools / "apksigner", "verify", "--print-certs", apk], text=True))
    shutil.copyfile(apk, output)
    if not signed:
        return {}
    if certificates != [CONFIG["android_certificate_sha256"]]:
        raise ValueError("The APK certificate differs from the committed release certificate")
    return {"signer_sha256": certificates[0]}


def web(output, work, version, code, signed):
    site = work / "site"
    run(sys.executable, "scripts/export_web.py", "--output", site, "--release")
    names = {path.name for path in site.iterdir()}
    if not {"index.html", "index.js", "index.wasm", "index.pck", "libktmbridge.wasm"} <= names:
        raise ValueError(f"The Web export is incomplete: {sorted(names)}")
    (site / "version.json").write_text(json.dumps({"version": version, "version_code": code}) + "\n")
    with zipfile.ZipFile(output, "x", zipfile.ZIP_DEFLATED) as archive:
        for path in sorted(site.rglob("*")):
            if path.is_file():
                archive.write(path, path.relative_to(site).as_posix())
    return {}


def ios(output, work, version, code, signed):
    """Compile for real devices. The package needs signing with an Apple account before install."""
    project = ROOT / "out/ios"
    shutil.rmtree(project, ignore_errors=True)
    project.mkdir(parents=True)
    run(os.environ["G"], "--headless", "--path", "client", "--import")
    run(os.environ["G"], "--headless", "--path", "client", "--export-release", "iOS", project / "Village.ipa")
    run("xcodebuild", "-project", project / "Village.xcodeproj", "-scheme", "Village", "-configuration", "Release",
        "-sdk", "iphoneos", "-destination", "generic/platform=iOS", "-derivedDataPath", work / "derived",
        "-quiet", "CODE_SIGNING_ALLOWED=NO", "CODE_SIGNING_REQUIRED=NO", "build")
    app = work / "derived/Build/Products/Release-iphoneos/Village.app"
    info = plistlib.loads((app / "Info.plist").read_bytes())
    expected = {"CFBundleIdentifier": CONFIG["application_id"], "CFBundleVersion": str(code),
                "CFBundleShortVersionString": version.rsplit(".", 1)[0], "MinimumOSVersion": "16.3"}
    if any(info.get(key) != value for key, value in expected.items()):
        raise ValueError(f"Info.plist differs from the release: { {key: info.get(key) for key in expected} }")
    architectures = subprocess.check_output(["lipo", "-archs", app / info["CFBundleExecutable"]], text=True).split()
    if architectures != ["arm64"]:
        raise ValueError(f"Expected an arm64 device binary, found {architectures}")
    (work / "ipa").mkdir()
    run("ditto", app, work / "ipa/Payload/Village.app")
    run("ditto", "-c", "-k", "--norsrc", work / "ipa", output)
    return {}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--platform", choices=FILES, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--source-sha", required=True)
    parser.add_argument("--signed", action="store_true", help="require the release signing key")
    args = parser.parse_args()
    if subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip() != args.source_sha:
        raise ValueError("The checkout differs from source_sha")
    version, code = read_version((ROOT / SETTINGS).read_text())
    output = args.output.resolve()
    output.mkdir(parents=True)
    package = output / FILES[args.platform]
    with tempfile.TemporaryDirectory() as temp, baked(CONFIG["origin"]):
        extra = {"android": android, "ios": ios, "web": web}[args.platform](
            package, Path(temp), version, code, args.signed)
    record = {"client_sha": args.source_sha, "version": version, "version_code": code, "tag": "product_v" + version,
              "platform": args.platform, "name": package.name, "bytes": package.stat().st_size,
              "sha256": sha256(package), "origin": CONFIG["origin"], **extra}
    (output / "artifact.json").write_text(json.dumps(record, indent=2) + "\n")
    print("PASS", json.dumps(record))


if __name__ == "__main__":
    main()
