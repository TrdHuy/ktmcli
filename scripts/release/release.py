#!/usr/bin/env python3
"""Bump the committed version, resolve a pinned release, then publish the verified players.

The contract matches the other components of the parent repository: one published
release per pinned commit, tagged product_v<version>, described by release-manifest.json.
"""
import argparse
import base64
import hashlib
import json
from pathlib import Path
import re
import subprocess
from urllib.parse import quote

ROOT = Path(__file__).resolve().parents[2]
SETTINGS = "client/export_presets.cfg"
BUILD_FILES = ("scripts/release/player.py", "scripts/release/config.json")
FILES = {
    "android": "Wayfarer-Android.apk",
    "ios": "Wayfarer-iOS-unsigned.ipa",
    "web": "Wayfarer-Web.zip",
}
# For Google Play. The parent repository expects exactly FILES, so the manifest lists this one apart.
BUNDLE = "Wayfarer-Android.aab"
MANIFEST = "release-manifest.json"
NAME = re.compile(r'(?m)^(version/name=")(\d+\.\d+\.\d+\.\d+)(")$')
CODE = re.compile(r"(?m)^(version/code=)(\d+)()$")
IOS_NAME = re.compile(r'(?m)^(application/short_version=")([\d.]+)(")$')
IOS_CODE = re.compile(r'(?m)^(application/version=")(\d+)(")$')
# A test build names itself freely, for example 1.0.0.3-dev33-35b61929.
ANY_NAME = re.compile(r'(?m)^(version/name=")([^"]+)(")$')
PARTS = ("major", "minor", "build", "patch")
ASSET_LIMIT = 2 << 30


class GitHubError(RuntimeError):
    def __init__(self, text):
        super().__init__(text.strip())
        match = re.search(r"HTTP (\d{3})", text)
        self.status = int(match[1]) if match else None


def gh(*command, body=None):
    call = subprocess.run(["gh", *command], input=None if body is None else json.dumps(body),
                          capture_output=True, text=True)
    if call.returncode:
        raise GitHubError(call.stderr)
    return call.stdout


def api(repo, endpoint, verb="GET", payload=None):
    args = ["api", "--method", verb, f"repos/{repo}/{endpoint}"]
    if payload is not None:
        args += ["--input", "-"]
    result = gh(*args, body=payload)
    return json.loads(result) if result.strip() else None


def optional(repo, endpoint):
    try:
        return api(repo, endpoint)
    except GitHubError as error:
        if error.status != 404:
            raise
        return None


def sha256(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def single(regex, text):
    matches = regex.findall(text)
    if len(matches) != 1:
        raise ValueError(f"Expected exactly one match for {regex.pattern}")
    return matches[0][1]


def read_version(settings):
    """Return (versionName, versionCode). iOS values must describe the same release."""
    name, code = single(NAME, settings), int(single(CODE, settings))
    if single(IOS_NAME, settings) != name.rsplit(".", 1)[0] or int(single(IOS_CODE, settings)) != code:
        raise ValueError("iOS and Android versions differ")
    if not 0 < code <= 2_100_000_000:
        raise ValueError("Android versionCode is out of range")
    return name, code


def stamp(settings, sha):
    """Return the project lines that tell the game which build it is. A name that carries the commit is kept as is."""
    name, commit = single(ANY_NAME, settings), sha[:8]
    label = name if commit in name else f"{name} ({commit})"
    return f'\n[application]\n\nconfig/version="{label}"\n'


def bump(settings, part):
    name, code = read_version(settings)
    numbers = [int(value) for value in name.split(".")]
    position = PARTS.index(part)
    numbers[position] += 1
    numbers[position + 1:] = [0] * (3 - position)
    name, code = ".".join(map(str, numbers)), code + 1
    # Apple accepts at most three numbers, so the build number tells patch releases apart.
    for regex, value in ((NAME, name), (CODE, code), (IOS_NAME, name.rsplit(".", 1)[0]), (IOS_CODE, code)):
        settings = regex.sub(lambda match: f"{match[1]}{value}{match[3]}", settings)
    return settings, *read_version(settings)


def content(repo, path, sha):
    return base64.b64decode(api(repo, f"contents/{path}?ref={sha}")["content"]).decode()


def tag_target(repo, tag):
    found = optional(repo, "git/ref/tags/" + quote(tag, safe=""))
    if found is None:
        return None
    target = found["object"]
    while target["type"] == "tag":
        target = api(repo, "git/tags/" + target["sha"])["object"]
    if target["type"] != "commit":
        raise ValueError(f"{tag} does not point to a commit")
    return target["sha"]


def releases(repo):
    pages = json.loads(gh("api", f"repos/{repo}/releases?per_page=100", "--paginate", "--slurp"))
    return [item for page in pages for item in page]


def uploaded(release):
    return {asset["name"]: (asset["size"], asset["digest"])
            for asset in release["assets"] if asset["state"] == "uploaded" and asset["size"] > 0}


def marker(sha):
    return f"<!-- wayfarer-release:{sha} -->"


def pin(repo, sha):
    """Resolve the version committed at sha. A complete release is reused, never rebuilt."""
    if not re.fullmatch(r"[0-9a-f]{40}", sha):
        raise ValueError("Pass the full 40-character source_sha from the gitlink")
    if api(repo, "git/commits/" + sha)["sha"] != sha:
        raise ValueError(f"{sha} does not identify the requested commit")
    version, code = read_version(content(repo, SETTINGS, sha))
    for path in BUILD_FILES:
        content(repo, path, sha)
    tag = "product_v" + version
    target = tag_target(repo, tag)
    if target not in (None, sha):
        raise ValueError(f"{tag} points to {target}, expected {sha}. Bump the version before releasing")
    current = next((item for item in releases(repo) if item["tag_name"] == tag), None)
    if current and current["draft"] and marker(sha) not in (current["body"] or ""):
        raise ValueError(f"{tag} has a draft belonging to another release")
    if current and not current["draft"]:
        missing = {*FILES.values(), MANIFEST} - uploaded(current).keys()
        if target != sha or missing:
            raise ValueError(f"Published {tag} is incomplete: {', '.join(sorted(missing)) or 'missing tag'}")
        print("Reusing " + current["html_url"])
    return {"ready": str(not current or current["draft"]).lower(), "sha": sha, "version": version,
            "code": code, "tag": tag}


def verify(artifacts, sha, version, code, tag):
    records = []
    for platform, name in FILES.items():
        folder = artifacts / f"component-player-{platform}"
        record = json.loads((folder / "artifact.json").read_text())
        expected = {"client_sha": sha, "version": version, "version_code": code, "tag": tag,
                    "platform": platform, "name": name}
        if any(record.get(key) != value for key, value in expected.items()):
            raise ValueError(f"{platform}: artifact does not belong to this release")
        path = folder / name
        if path.stat().st_size != record["bytes"] or sha256(path) != record["sha256"] \
                or not 0 < record["bytes"] < ASSET_LIMIT:
            raise ValueError(f"{platform}: wrong checksum or unsupported asset size")
        if platform == "android" and not re.fullmatch("[0-9a-f]{64}", record.get("signer_sha256", "")):
            raise ValueError("android: the APK is not signed with the release key")
        if platform == "android":
            bundle = record.get("bundle", {})
            package = folder / BUNDLE
            if bundle.get("name") != BUNDLE or not package.is_file() or sha256(package) != bundle["sha256"] \
                    or package.stat().st_size != bundle["bytes"]:
                raise ValueError("android: the AAB is missing or has a wrong checksum")
            if bundle.get("signer_sha256") != record["signer_sha256"]:
                raise ValueError("android: the AAB and the APK are signed with different keys")
        records.append((path, record))
    if len({record["origin"] for _, record in records}) != 1:
        raise ValueError("Players use different server origins")
    return records


def submodules(repo, sha):
    tree = {item["path"]: item for item in api(repo, f"git/trees/{sha}?recursive=1")["tree"]}
    return {path: item["sha"] for path, item in tree.items() if item["type"] == "commit"}


def notes(repo, sha, tag, version, origin, published):
    previous = next((item["tag_name"] for item in published
                     if not item["draft"] and item["tag_name"].startswith("product_v")), None)
    changes = ""
    if previous:
        changes = "\n" + api(repo, "releases/generate-notes", "POST", {
            "tag_name": tag, "target_commitish": sha, "previous_tag_name": previous})["body"] + "\n"
    return (f"Client Godot {version}, commit {sha}.\n\n"
            "| File | Cách dùng |\n| --- | --- |\n"
            f"| `{FILES['android']}` | Cài trực tiếp trên Android. |\n"
            f"| `{BUNDLE}` | Tải lên Google Play. Không cài trực tiếp được. |\n"
            f"| `{FILES['ios']}` | Chưa ký. Cần ký lại bằng tài khoản Apple Developer mới cài được lên máy thật. |\n"
            f"| `{FILES['web']}` | Giải nén rồi phục vụ bằng máy chủ web. Trang chứa game phải cung cấp tuyến WebSocket. |\n\n"
            f"Máy chủ ghi sẵn: `{origin}` (QA). Mã SHA-256 nằm trong `{MANIFEST}`.\n"
            f"{changes}\n{marker(sha)}")


def publish(repo, sha, artifacts, run_id):
    state = pin(repo, sha)
    if state["ready"] != "true":
        return
    tag, version = state["tag"], state["version"]
    records = verify(artifacts, sha, version, state["code"], tag)
    bundle = next(record.pop("bundle") for _, record in records if record["platform"] == "android")
    manifest = artifacts / MANIFEST
    manifest.write_text(json.dumps({
        "schema": 1, "tag": tag, "client_sha": sha, "version": version, "version_code": state["code"],
        "submodules": submodules(repo, sha), "release_id": run_id,
        "assets": [record for _, record in records], "store_assets": [bundle]}, indent=2) + "\n")
    files = {path.name: path for path in [
        manifest, artifacts / "component-player-android" / BUNDLE, *(path for path, _ in records)]}
    expected = {name: (path.stat().st_size, "sha256:" + sha256(path)) for name, path in files.items()}
    existing = releases(repo)
    for draft in existing:
        # pin() has confirmed that a draft with this tag belongs to this commit.
        if draft["tag_name"] == tag:
            api(repo, f"releases/{draft['id']}", "DELETE")
    if tag_target(repo, tag) is None:
        api(repo, "git/refs", "POST", {"ref": "refs/tags/" + tag, "sha": sha})
    release = api(repo, "releases", "POST", {
        "tag_name": tag, "target_commitish": sha, "draft": True, "name": "Wayfarer " + version,
        "body": notes(repo, sha, tag, version, records[0][1]["origin"], existing)})
    gh("release", "upload", tag, *map(str, files.values()), "--repo", repo)
    if uploaded(api(repo, f"releases/{release['id']}")) != expected or tag_target(repo, tag) != sha:
        raise ValueError("Release assets or tag changed before publication")
    print("Published: " + api(repo, f"releases/{release['id']}", "PATCH", {"tag_name": tag, "draft": False})["html_url"])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    command = commands.add_parser("bump")
    command.add_argument("--part", choices=PARTS, default="patch")
    commands.add_parser("version")
    commands.add_parser("stamp").add_argument("--source-sha", required=True)
    for name in ("pin", "publish"):
        command = commands.add_parser(name)
        command.add_argument("--repo", required=True)
        command.add_argument("--source-sha", required=True)
        if name == "publish":
            command.add_argument("--artifacts", type=Path, required=True)
            command.add_argument("--run-id", required=True)
    args = parser.parse_args()
    if args.command == "publish":
        publish(args.repo, args.source_sha, args.artifacts, args.run_id)
        return
    if args.command == "stamp":
        print(stamp((ROOT / SETTINGS).read_text(), args.source_sha), end="")
        return
    if args.command == "pin":
        values = pin(args.repo, args.source_sha)
    else:
        path = ROOT / SETTINGS
        settings = path.read_text()
        if args.command == "bump":
            settings, version, code = bump(settings, args.part)
            path.write_text(settings)
        version, code = read_version(settings)
        values = {"version": version, "code": code}
    for key, value in values.items():
        print(f"{key}={value}")


if __name__ == "__main__":
    main()
