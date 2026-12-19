import datetime as dt
import hashlib
import importlib.machinery
import importlib.util
import io
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import Mock, patch
import zipfile

HERE = Path(__file__).resolve().parent


def load(name, file):
    loader = importlib.machinery.SourceFileLoader(name, str(HERE / "game" / file))
    module = importlib.util.module_from_spec(importlib.util.spec_from_loader(name, loader))
    loader.exec_module(module)
    return module


renew, game = load("game_renew", "renew.py"), load("game_install", "kt-ios-game")
SHA = "a" * 40


def expires(hours):
    return (renew.now + dt.timedelta(hours=hours)).replace(tzinfo=None).isoformat() + "Z"


class Renewal(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        config = self.root / "config.json"
        config.write_text(json.dumps({"udid": "fixture", "port": 1}))
        for target, values in ((renew, dict(D=self.root, META=self.root / "metadata.json", RESULT=self.root / "result.json",
                                            playing=Mock(return_value=False))),
                               (renew.kt, dict(CONFIG=config, BLOCK=self.root / "block", FORCE=self.root / "force",
                                               CURRENT=self.root / "current", devices=Mock(return_value=["fixture"]),
                                               inspect_device=Mock()))):
            patcher = patch.multiple(target, **values)
            patcher.start()
            self.addCleanup(patcher.stop)
        (self.root / "source.ipa").write_bytes(b"old")

    def run_main(self, hours, *args, result=None, **effect):
        (self.root / "metadata.json").write_text(json.dumps({"team": "T", "expires": expires(hours)}))
        if result:
            (self.root / "result.json").write_text(json.dumps(result))
        with patch.object(renew.sys, "argv", ["renew.py", *args]), patch("builtins.print"), \
                patch.object(renew, "renew", **(effect or {"return_value": {"expires": expires(168)}})) as call:
            return renew.main(), call

    def test_renews_only_in_the_last_48_hours(self):
        self.run_main(49)[1].assert_not_called()
        self.run_main(47)[1].assert_called_once()

    def test_waits_while_the_game_is_open_until_two_hours_remain(self):
        renew.playing.return_value = True
        self.run_main(10)[1].assert_not_called()
        self.run_main(1)[1].assert_called_once()

    def test_apple_error_backs_off_but_anisette_error_does_not(self):
        at = (renew.now - dt.timedelta(hours=1)).isoformat()
        self.run_main(10, result={"ok": False, "at": at, "message": "Apple chưa cấp hồ sơ."})[1].assert_not_called()
        self.run_main(10, result={"ok": False, "at": at, "message": "Máy chủ xác minh lỗi"})[1].assert_called_once()

    def test_timer_does_nothing_before_the_first_install(self):
        (self.root / "source.ipa").unlink()
        self.run_main(1)[1].assert_not_called()

    def test_failed_install_keeps_the_previous_source(self):
        new = self.root / "new.ipa"
        new.write_bytes(b"new")
        code, _ = self.run_main(100, "--install", str(new), side_effect=RuntimeError("x"))
        self.assertEqual((code, (self.root / "source.ipa").read_bytes()), (1, b"old"))
        code, _ = self.run_main(100, "--install", str(new))
        self.assertEqual((code, (self.root / "source.ipa").read_bytes()), (0, b"new"))

    def test_only_anisette_errors_are_retried(self):
        broken = Mock(returncode=1, stdout="panicked at omnisette/src/remote_anisette_v3.rs")
        with patch.object(renew.subprocess, "run", side_effect=[broken, Mock(returncode=0)]) as call, \
                patch.object(renew.time, "sleep"), patch("builtins.print"):
            renew.plume("sign")
            self.assertEqual(call.call_count, 2)
        with patch.object(renew.subprocess, "run", return_value=Mock(returncode=1, stdout="2FA required")) as call:
            with self.assertRaisesRegex(RuntimeError, "đăng nhập"):
                renew.plume("sign")
            self.assertEqual(call.call_count, 1)

    def test_control_app_retry_skips_login_errors(self):
        with patch.object(renew.kt, "current", return_value={"expires": expires(5)}), patch("builtins.print"):
            renew.cfg["udid"] = "fixture"
            renew.kt.BLOCK.write_text("Cần đăng nhập hoặc OTP.")
            renew.unblock_control_app()
            self.assertFalse(renew.kt.FORCE.exists())
            renew.kt.BLOCK.write_text("Chưa rõ nguyên nhân.")
            renew.unblock_control_app()
            self.assertTrue(renew.kt.FORCE.exists())


class Download(unittest.TestCase):
    def archive(self, **changes):
        ipa = b"ipa"
        meta = {"platform": "ios", "client_sha": SHA, "sha256": hashlib.sha256(ipa).hexdigest(), "version": "1",
                "origin": "http://fixture/", **changes}
        buffer = io.BytesIO()
        with zipfile.ZipFile(buffer, "w") as out:
            out.writestr("artifact.json", json.dumps(meta))
            out.writestr(game.IPA, ipa)
        return buffer.getvalue()

    def fetch(self, data, digest=None):
        with tempfile.TemporaryDirectory() as folder, patch.object(game, "BUILDS", Path(folder) / "b"), \
                patch.object(game, "call", return_value=data), patch.object(game, "say"):
            item = {"id": 1, "size_in_bytes": 1, "digest": digest or "sha256:" + hashlib.sha256(data).hexdigest()}
            return game.download(item, SHA).read_bytes()

    def test_accepts_only_the_requested_commit_and_digest(self):
        self.assertEqual(self.fetch(self.archive()), b"ipa")
        for changes in ({"client_sha": "b" * 40}, {"platform": "android"}, {"sha256": "0" * 64}):
            with self.assertRaisesRegex(RuntimeError, "commit hoặc SHA-256"):
                self.fetch(self.archive(**changes))
        with self.assertRaisesRegex(RuntimeError, "GitHub"):
            self.fetch(self.archive(), "sha256:" + "0" * 64)

    def test_rejects_pull_requests_from_forks(self):
        with patch.object(game, "call", return_value={"head": {"repo": {"full_name": "other/ktmcli"}, "sha": SHA, "ref": "x"}}):
            with self.assertRaisesRegex(RuntimeError, "repo khác"):
                game.resolve("12")


if __name__ == "__main__":
    unittest.main()
