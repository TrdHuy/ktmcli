"""Check the release contract without network access."""
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest
from unittest.mock import patch

import player
import release

SHA = "a" * 40
SETTINGS = (release.ROOT / release.SETTINGS).read_text()


class FakeHub:
    def __init__(self):
        self.tags, self.releases, self.calls, self.manifests = {}, [], [], []

    def api(self, repo, endpoint, verb="GET", payload=None):
        self.calls.append((verb, endpoint))
        if endpoint.startswith("git/commits/"):
            return {"sha": endpoint.rsplit("/", 1)[1]}
        if endpoint.startswith("git/ref/tags/"):
            tag = endpoint.rsplit("/", 1)[1]
            if tag not in self.tags:
                raise release.GitHubError("HTTP 404")
            return {"object": {"type": "commit", "sha": self.tags[tag]}}
        if endpoint == "git/refs":
            self.tags[payload["ref"].removeprefix("refs/tags/")] = payload["sha"]
            return {}
        if endpoint.startswith("git/trees/"):
            return {"tree": [{"path": "external/ktmcore", "type": "commit", "sha": "c" * 40}]}
        if endpoint == "releases/generate-notes":
            return {"body": "Thay đổi từ " + payload["previous_tag_name"]}
        if endpoint == "releases":
            self.releases.insert(0, dict(payload, id=len(self.releases) + 1, assets=[], html_url="https://example.invalid"))
            return self.releases[0]
        item = next(entry for entry in self.releases if entry["id"] == int(endpoint.rsplit("/", 1)[1]))
        if verb == "DELETE":
            self.releases.remove(item)
        elif verb == "PATCH":
            item.update(payload)
        return item

    def gh(self, *command, body=None):
        if command[0] == "api":
            return json.dumps([self.releases])
        tag, paths = command[2], command[3:-2]
        item = next(entry for entry in self.releases if entry["tag_name"] == tag)
        for path in map(Path, paths):
            data = path.read_bytes()
            if path.name == release.MANIFEST:
                self.manifests.append(data)
            item["assets"].append({"name": path.name, "state": "uploaded", "size": len(data),
                                   "digest": "sha256:" + hashlib.sha256(data).hexdigest()})
        return ""


class ReleaseTests(unittest.TestCase):
    def setUp(self):
        self.hub = FakeHub()
        for name, value in (("api", self.hub.api), ("gh", self.hub.gh), ("content", lambda *args: SETTINGS)):
            patcher = patch.object(release, name, value)
            patcher.start()
            self.addCleanup(patcher.stop)
        self.folder = tempfile.TemporaryDirectory()
        self.addCleanup(self.folder.cleanup)
        self.version, self.code = release.read_version(SETTINGS)
        self.tag = "product_v" + self.version

    def artifacts(self, **changes):
        root = Path(tempfile.mkdtemp(dir=self.folder.name))
        for platform, name in release.FILES.items():
            folder = root / f"component-player-{platform}"
            folder.mkdir()
            (folder / name).write_bytes(platform.encode())
            record = {"client_sha": SHA, "version": self.version, "version_code": self.code, "tag": self.tag,
                      "platform": platform, "name": name, "bytes": len(platform), "origin": "http://server/",
                      "sha256": hashlib.sha256(platform.encode()).hexdigest()}
            if platform == "android":
                record["signer_sha256"] = "d" * 64
                (folder / release.BUNDLE).write_bytes(b"bundle")
                record["bundle"] = {"name": release.BUNDLE, "bytes": 6, "signer_sha256": "d" * 64,
                                    "sha256": hashlib.sha256(b"bundle").hexdigest()}
            record.update(changes.get(platform, {}))
            (folder / "artifact.json").write_text(json.dumps(record))
        return root

    def test_bump_keeps_platforms_together(self):
        settings = SETTINGS.replace(self.version, "1.2.3.4").replace(
            f'short_version="{self.version.rsplit(".", 1)[0]}"', 'short_version="1.2.3"')
        for part, expected in (("patch", "1.2.3.5"), ("build", "1.2.4.0"), ("minor", "1.3.0.0"), ("major", "2.0.0.0")):
            changed, name, code = release.bump(settings, part)
            self.assertEqual((name, code), (expected, self.code + 1))
            self.assertIn(f'application/short_version="{expected.rsplit(".", 1)[0]}"', changed)
            self.assertIn(f'application/version="{code}"', changed)
        with self.assertRaisesRegex(ValueError, "differ"):
            release.read_version(release.IOS_CODE.sub(r"\g<1>99\3", SETTINGS))

    def test_publish_then_reuse(self):
        self.hub.releases.append({"tag_name": "product_v0.9.0.0", "draft": False, "assets": [], "id": 90, "body": ""})
        release.publish("o/r", SHA, self.artifacts(), "7")
        item = self.hub.releases[0]
        self.assertFalse(item["draft"])
        self.assertEqual(self.hub.tags[self.tag], SHA)
        self.assertEqual({asset["name"] for asset in item["assets"]}, {*release.FILES.values(), release.BUNDLE, release.MANIFEST})
        manifest = json.loads(self.hub.manifests[-1])
        # The parent repository refuses a manifest whose assets are not exactly these three.
        self.assertEqual([record["name"] for record in manifest["assets"]], list(release.FILES.values()))
        self.assertEqual([record["name"] for record in manifest["store_assets"]], [release.BUNDLE])
        self.assertIn("Thay đổi từ product_v0.9.0.0", item["body"])
        self.assertEqual(release.pin("o/r", SHA)["ready"], "false")
        with self.assertRaisesRegex(ValueError, "Bump the version"):
            release.pin("o/r", "b" * 40)
        item["assets"] = [asset for asset in item["assets"] if asset["name"] != release.BUNDLE]
        self.assertEqual(release.pin("o/r", SHA)["ready"], "false", "releases without an AAB stay usable")
        item["assets"].pop()
        with self.assertRaisesRegex(ValueError, "incomplete"):
            release.pin("o/r", SHA)

    def test_interrupted_draft_is_rebuilt_but_foreign_drafts_are_kept(self):
        draft = {"tag_name": self.tag, "draft": True, "assets": [], "id": 50, "body": release.marker(SHA)}
        self.hub.releases.append(draft)
        release.publish("o/r", SHA, self.artifacts(), "7")
        self.assertNotIn(draft, self.hub.releases)
        self.hub.releases[:] = [dict(draft, body="Bản nháp viết tay")]
        self.hub.tags.clear()
        with self.assertRaisesRegex(ValueError, "another release"):
            release.publish("o/r", SHA, self.artifacts(), "7")

    def test_wrong_players_never_create_a_tag(self):
        for changes, message in (({"ios": {"version": "9.9.9.9"}}, "does not belong"), ({"web": {"sha256": "0" * 64}}, "checksum"),
                                 ({"android": {"signer_sha256": ""}}, "release key"),
                                 ({"android": {"bundle": {}}}, "AAB is missing"), ({"android": {"signer_sha256": "e" * 64}}, "different keys"), ({"web": {"origin": "http://other/"}}, "origins")):
            with self.assertRaisesRegex(ValueError, message):
                release.publish("o/r", SHA, self.artifacts(**changes), "7")
        self.assertFalse(self.hub.tags or self.hub.releases)


class StampTests(unittest.TestCase):
    """The game reads its build name from the project. Only the export may see that line."""

    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name)
        for name in (release.SETTINGS, "client/project.godot", "scripts/package.sh", "scripts/release/release.py"):
            (self.root / name).parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(release.ROOT / name, self.root / name)
        self.project = self.root / "client/project.godot"
        self.plain = self.project.read_bytes()

    def package(self, name, origin="", code=0):
        """Run package.sh with stand-in tools. The stand-in editor keeps the project it was given."""
        settings = self.root / release.SETTINGS
        settings.write_text(release.NAME.sub(rf"\g<1>{name}\3", SETTINGS))
        tools = {"editor": f'cp client/project.godot seen; : > out/field.apk; exit {code}',
                 "sdk/build-tools/36.1.0/apksigner": "exit 0", "bin/git": f"echo {SHA}", "bin/shasum": "exit 0"}
        for abi in ("arm64", "x86_64"):
            tools[f"client/src/infra/platform/ktmcore/libktmbridge.android.{abi}.so"] = ""
        for path, body in tools.items():
            tool = self.root / path
            tool.parent.mkdir(parents=True, exist_ok=True)
            tool.write_text("#!/bin/sh\n" + body + "\n")
            tool.chmod(0o755)
        env = {"PATH": f"{self.root / 'bin'}:{os.environ['PATH']}", "G": str(self.root / "editor"),
               "ANDROID_HOME": str(self.root / "sdk"), "KTM_ORIGIN": origin}
        env |= {f"GODOT_ANDROID_KEYSTORE_RELEASE_{key}": "stand-in" for key in ("PATH", "USER", "PASSWORD")}
        done = subprocess.run(["bash", "scripts/package.sh"], cwd=self.root, env=env, capture_output=True, text=True)
        self.assertEqual(self.project.read_bytes(), self.plain, "package.sh must put the project back")
        return done

    def test_name_never_repeats_the_commit(self):
        for name, label in (("1.2.3.4", "1.2.3.4 (aaaaaaaa)"), ("1.2.3.4-dev33-aaaaaaaa", "1.2.3.4-dev33-aaaaaaaa")):
            line = f'\n[application]\n\nconfig/version="{label}"\n'
            self.assertEqual(release.stamp(f'version/name="{name}"\n', SHA), line)
            for origin in ("", "http://server/"):
                done = self.package(name, origin)
                self.assertEqual(done.returncode, 0, done.stderr)
                seen = (self.root / "seen").read_text()
                self.assertTrue(seen.startswith(self.plain.decode() + line))
                self.assertEqual("[ktm_endpoint]" in seen, bool(origin))

    def test_project_returns_after_a_failed_build(self):
        self.assertEqual(self.package("1.2.3.4", code=3).returncode, 3)
        self.assertEqual(self.package("1.2.3.4", "not a url").returncode, 2)

    def test_release_build_carries_the_name(self):
        with patch.object(player, "ROOT", self.root), self.assertRaisesRegex(RuntimeError, "export failed"):
            with player.baked("http://server/", SHA):
                seen = self.project.read_text()
                raise RuntimeError("export failed")
        self.assertIn(release.stamp(SETTINGS, SHA), seen)
        self.assertIn('origin="http://server/"', seen)
        self.assertEqual(self.project.read_bytes(), self.plain)


if __name__ == "__main__":
    unittest.main()
