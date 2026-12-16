"""S23+ safety checks with synthetic ADB responses."""
import unittest
from unittest.mock import Mock, call, patch

from phone_smoke import Phone, smoke


class PhoneChecks(unittest.TestCase):
    def test_locked_or_busy(self):
        for reason in ["locked", "busy"]:
            phone = Phone("example")
            phone.shell = Mock(side_effect=["SM-S916B", "Physical size: 1080x2340",
                                           "mWakefulness=Awake", "showing="+("true" if reason=="locked" else "false"), "22"])
            phone.adb = Mock()
            with self.assertRaises(RuntimeError):
                phone.install(None)
            phone.adb.assert_not_called()

    @patch("phone_smoke.time.sleep")
    @patch("phone_smoke.Tablet.tap")
    def test_confirm_uses_scaled_canvas(self, tap, _sleep):
        phone = Phone("example")
        phone.focus = Mock()
        phone.wait = Mock(side_effect=["UPDATE_CONFIRM", "VILLAGE_READY"])
        phone.shell = Mock(return_value="Rect(0, 0 - 2340, 1080)")
        phone.ready()
        tap.assert_called_once_with(1001, 697)
        phone.wait.assert_called_with("VILLAGE_READY", 480)

    def test_no_unexpected_taps(self):
        phone = Phone("example")
        phone.adb = Mock()
        with self.assertRaises(KeyError):
            phone.tap(0, 0)
        phone.adb.assert_not_called()

    def test_marker_only(self):
        phone = Phone("example")
        phone.pid = "12"
        phone.since = "1700000000.000"
        phone.adb = Mock(return_value=b"I godot: ENTER_OK map=6")
        self.assertEqual(phone.wait(r"ENTER_OK map=6\b"), "ENTER_OK map=6")
        self.assertIn("-m 1 -e", phone.adb.call_args.args[1])

    def test_leave_previous_reverse_mapping(self):
        phone = Mock(spec=Phone)
        old = b"usb tcp:41911 tcp:41911"
        current = old + b"\nusb tcp:41980 tcp:42980"
        phone.adb.side_effect = [old, current, current, b""]
        phone.login.side_effect = TimeoutError()
        with self.assertRaises(TimeoutError):
            smoke(phone, None, None)
        phone.stop.assert_called_once_with()
        removed = [c for c in phone.adb.call_args_list if "--remove" in c.args]
        self.assertEqual(removed, [call("reverse", "--remove", "tcp:41980")])


if __name__ == "__main__":
    unittest.main()
