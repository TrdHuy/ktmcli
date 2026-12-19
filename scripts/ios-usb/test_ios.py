import datetime as dt
from pathlib import Path
import tempfile
import unittest
from unittest.mock import Mock, patch

import kt_ios as ios


class RenewalTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        root = Path(tmp.name)
        paths = patch.multiple(ios, ROOT=root, CURRENT=root / "current")
        paths.start()
        self.addCleanup(paths.stop)
        self.old = {"expires": "2030-01-02T00:00:00Z"}
        self.new = {"expires": "2030-01-08T00:00:00Z"}
        self.runner = Mock(cfg={"udid": "fixture"})
        old_folder = root / "previous"
        old_folder.mkdir()
        ios.publish(old_folder, self.old)

    def test_expiration_boundary(self):
        now = dt.datetime(2030, 1, 1, tzinfo=dt.timezone.utc)
        self.assertFalse(ios.due(self.old, 23, now))
        self.assertTrue(ios.due(self.old, 24, now))
        self.assertTrue(ios.due(self.old, 0, now + dt.timedelta(days=2)))

    def test_auth_required(self):
        with patch.object(ios, "prepare", side_effect=RuntimeError(ios.failure("2FA"))):
            with self.assertRaisesRegex(RuntimeError, "OTP"):
                ios.renew(self.runner, self.old)
        self.runner.stop.assert_not_called()
        self.assertEqual(ios.current(), self.old)

    def test_unchanged_expiration(self):
        with patch.object(ios, "prepare", return_value=self.old):
            with self.assertRaisesRegex(RuntimeError, "hạn mới"):
                ios.renew(self.runner, self.old)
        self.runner.stop.assert_not_called()
        self.assertEqual(ios.current(), self.old)

    @patch.object(ios, "run")
    def test_health_failure_rolls_back(self, install):
        self.runner.start.side_effect = [RuntimeError("WDA"), None]
        with patch.object(ios, "prepare", return_value=self.new):
            with self.assertRaisesRegex(RuntimeError, "WDA"):
                ios.renew(self.runner, self.old)
        self.assertEqual(install.call_count, 2)
        self.runner.start.assert_called_with(self.old)
        self.assertEqual(ios.current(), self.old)

    @patch.object(ios, "run")
    def test_publish_after_health(self, install):
        self.runner.start.side_effect = lambda _: self.assertEqual(ios.current(), self.old)
        with patch.object(ios, "prepare", return_value=self.new):
            ios.renew(self.runner, self.old)
        self.assertEqual(ios.current(), self.new)

    @patch.object(ios, "devices", return_value=[])
    def test_missing(self, _):
        with self.assertRaisesRegex(RuntimeError, "USB"):
            ios.inspect_device(self.runner.cfg)

    @patch.object(ios, "devices", return_value=["fixture"])
    @patch.object(ios, "run", side_effect=RuntimeError("pair"))
    def test_pairing(self, *_):
        with self.assertRaisesRegex(RuntimeError, "Tin cậy"):
            ios.inspect_device(self.runner.cfg)

    @patch.object(ios, "report")
    @patch.object(ios, "devices", side_effect=RuntimeError("WDA"))
    def test_backoff(self, *_):
        with patch.object(ios.time, "sleep", side_effect=[None]*6 + [KeyboardInterrupt]) as sleep:
            with self.assertRaises(KeyboardInterrupt):
                ios.supervise(self.runner.cfg)
        self.assertEqual([c.args[0] for c in sleep.call_args_list], [2,4,8,16,32,60,60])

    def test_locked_and_unknown(self):
        self.assertIn("mở khóa", ios.failure("DeviceLocked"))
        self.assertIn("Chưa rõ", ios.failure("unknown"))


if __name__ == "__main__":
    unittest.main()
