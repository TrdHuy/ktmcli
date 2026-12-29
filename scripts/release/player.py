#!/usr/bin/env python3
"""Build one player for the committed version and record the identity of the package."""
import argparse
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

from release import BUNDLE, FILES, ROOT, SETTINGS, read_version, sha256, stamp
import signing

CONFIG = json.loads((ROOT / "scripts/release/config.json").read_text())
ORIGIN = re.compile(r"https?://[A-Za-z0-9.:\[\]-]+(/[A-Za-z0-9._~/-]*)?")


def run(*command, **options):
    subprocess.run([str(item) for item in command], cwd=ROOT, check=True, **options)


@contextmanager
def changed(path, data):
    original = path.read_bytes()
    path.write_bytes(data)
    try:
        yield
    finally:
        path.write_bytes(original)


@contextmanager
def baked(origin, sha):
    """Write the server origin and the build name into the project for this export only."""
    if not ORIGIN.fullmatch(origin):
        raise ValueError("The origin is not a plain http(s) URL")
    project = ROOT / "client/project.godot"
    lines = f'\n[ktm_endpoint]\n\norigin="{origin}"\n' + stamp((ROOT / SETTINGS).read_text(), sha)
    with changed(project, project.read_bytes() + lines.encode()):
        yield


def android(output, work, version, code, sha, signed):
    env = {key: value for key, value in os.environ.items()
           if not key.startswith(("SYNCLAB_SIGNING", "GODOT_ANDROID_KEYSTORE", "KTM_ORIGIN"))}
    # Read the key before the long build. The build itself never sees it.
    key = signing.api_key(CONFIG["signing"]["profile"]) if signed else None
    run(os.environ["G"], "--headless", "--path", "client", "--import", env=env)
    run("bash", "scripts/package.sh", env=env)
    # package.sh signs with a throwaway key. The service replaces that signature.
    apk = ROOT / "out/field.apk"
    metadata = {"repo": os.environ.get("GITHUB_REPOSITORY", "local"), "target": "release", "version": version,
                "versionCode": str(code), "sha": sha, "run_id": os.environ.get("GITHUB_RUN_ID", "local"),
                "framework": "ktmcli"}
    if signed:
        built, apk = apk, work / output.name
        signing.sign(built, apk, CONFIG["signing"]["url"], CONFIG["signing"]["profile"],
                     metadata | {"artifactType": "apk"}, key)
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
    bundle = {"bundle": android_bundle(output.with_name(BUNDLE), work, version, code, metadata, key, env)}
    if not signed:
        return bundle
    if certificates != [CONFIG["signing"]["certificate_sha256"]]:
        raise ValueError("The APK certificate differs from the committed release certificate")
    return {"signer_sha256": certificates[0], **bundle}


def android_bundle(output, work, version, code, metadata, key, env):
    """Export the bundle for Google Play. Godot only writes one through its Gradle template."""
    built = ROOT / "out" / output.name
    built.unlink(missing_ok=True)
    template = ROOT / "client/android"
    shutil.rmtree(template, ignore_errors=True)
    settings = ROOT / SETTINGS
    preset = settings.read_text().replace("package/signed=true\n", "package/signed=false\n"
                                          "gradle_build/use_gradle_build=true\ngradle_build/export_format=1\n")
    try:
        with changed(settings, preset.encode()):
            run(os.environ["G"], "--headless", "--path", "client", "--install-android-build-template",
                "--export-release", "Android", built, env=env)
    finally:
        shutil.rmtree(template, ignore_errors=True)
    check_bundle(built, work, version, code)
    if key:
        signing.sign(built, output, CONFIG["signing"]["url"], CONFIG["signing"]["profile"],
                     metadata | {"artifactType": "aab"}, key)
    else:
        shutil.copyfile(built, output)
    record = {"name": output.name, "bytes": output.stat().st_size, "sha256": sha256(output)}
    if key:
        if "jar verified." not in subprocess.check_output(["jarsigner", "-verify", output], text=True):
            raise ValueError("The AAB signature is not valid")
        certificates = [value.replace(":", "").lower() for value in re.findall(
            r"SHA256: ([0-9A-F:]{95})", subprocess.check_output(["keytool", "-printcert", "-jarfile", output], text=True))]
        if certificates != [CONFIG["signing"]["certificate_sha256"]]:
            raise ValueError("The AAB certificate differs from the committed release certificate")
        record["signer_sha256"] = certificates[0]
    return record


def check_bundle(path, work, version, code):
    """Check what Google Play refuses after upload: identity, target API, 64-bit code and 16 KB pages."""
    manifest = subprocess.check_output(["java", "-jar", os.environ["BUNDLETOOL"], "dump", "manifest",
                                        "--bundle", path], text=True)
    for field in (f'package="{CONFIG["application_id"]}"', f'android:versionCode="{code}"',
                  f'android:versionName="{version}"', f'android:targetSdkVersion="{CONFIG["target_sdk"]}"'):
        if field not in manifest:
            raise ValueError(f"The AAB does not carry {field}")
    readelf = next(Path(os.environ["ANDROID_NDK_HOME"]).glob("toolchains/llvm/prebuilt/*/bin/llvm-readelf"))
    with zipfile.ZipFile(path) as bundle:
        libraries = [name for name in bundle.namelist() if name.startswith("base/lib/")]
        bundle.extractall(work / "bundle", libraries)
    for abi, suffix in (("arm64-v8a", "arm64"), ("x86_64", "x86_64")):
        if not {f"base/lib/{abi}/libgodot_android.so", f"base/lib/{abi}/libktmbridge.android.{suffix}.so"} <= set(libraries):
            raise ValueError(f"The AAB misses native code for {abi}")
    for name in libraries:
        segments = subprocess.check_output([readelf, "-lW", work / "bundle" / name], text=True)
        if any(int(line.split()[-1], 16) < 0x4000 for line in segments.splitlines() if line.split()[:1] == ["LOAD"]):
            raise ValueError(f"{name} does not support 16 KB pages")


def web(output, work, version, code, sha, signed):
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


def ios(output, work, version, code, sha, signed):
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
    parser.add_argument("--signed", action="store_true", help="sign Android with the Synclab service")
    args = parser.parse_args()
    if subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip() != args.source_sha:
        raise ValueError("The checkout differs from source_sha")
    version, code = read_version((ROOT / SETTINGS).read_text())
    output = args.output.resolve()
    output.mkdir(parents=True)
    package = output / FILES[args.platform]
    with tempfile.TemporaryDirectory() as temp, baked(CONFIG["origin"], args.source_sha):
        extra = {"android": android, "ios": ios, "web": web}[args.platform](
            package, Path(temp), version, code, args.source_sha, args.signed)
    record = {"client_sha": args.source_sha, "version": version, "version_code": code, "tag": "product_v" + version,
              "platform": args.platform, "name": package.name, "bytes": package.stat().st_size,
              "sha256": sha256(package), "origin": CONFIG["origin"], **extra}
    (output / "artifact.json").write_text(json.dumps(record, indent=2) + "\n")
    print("PASS", json.dumps(record))


if __name__ == "__main__":
    main()
