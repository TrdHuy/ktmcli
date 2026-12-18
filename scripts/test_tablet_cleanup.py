"""No device, credentials or network required."""
import contextlib
import io
import signal
import unittest
from unittest.mock import Mock, call, patch
import tablet_smoke as app


class TabletCleanup(unittest.TestCase):
    def setUp(self):
        self.args = Mock(framing=None, perf=False, team=False, team_image=None, portrait_image=None,
                         chat=False, item_image=None, settings_image=None, evidence=None, gates=False, clock=False)
        self.device = Mock(spec=app.Tablet)

    def test_native_session_must_follow_one_role(self):
        steps = ["KTM_WORLD_LOGIN native 20 100 101 ROSTER", "KTM_ENTRY native 104",
                 "KTM_ENTRY native 105", "KTM_CLOCK native 105", "KTM_ENTRY native 106 READY",
                 "KTM_SKILL_TREE native groups", "KTM_GATES native map=28", "KTM_GATES native map=6"]
        app.verify_session_log("\n".join(steps))
        for bad in (steps[1:], steps[:2] + steps[1:], steps[:-1], steps + ["KTM_GEAR mismatch score"],
                    steps[:-2] + steps[-2:][::-1], steps[:-1] + ["KTM_GATES native map=60"]):
            with self.assertRaises(RuntimeError):
                app.verify_session_log("\n".join(bad))

    def test_social_only(self):
        self.args.core_social = self.args.team = True
        lines = ["KTM_TEAM native SNAPSHOT", "KTM_CONTACTS native REQUEST", "KTM_CONTACTS native SNAPSHOT"]
        self.device.start_since, self.device.pid = "100", "42"
        self.device.shell.return_value = "\n".join(lines)
        app.run(self.device, self.args)
        self.device.inspect_team.assert_called_once()
        self.device.open_bag.assert_not_called()
        self.device.gate_rounds.assert_not_called()
        self.assertEqual(self.device.mock_calls[-1], call.stop())
        for bad in (lines[1:], lines[:-1], lines + ["KTM_TEAM mismatch"]):
            with self.assertRaises(RuntimeError):
                app.verify_social_log("\n".join(bad))

    def test_inspect_only(self):
        self.args.item_image = "detail.png"
        app.run(self.device, self.args)
        self.device.tap.assert_called_once_with(603, 373)
        self.device.wait.assert_called_once_with("BAG_SELECTED", 10)
        self.device.capture.assert_called_with("detail.png")
        self.device.gate_rounds.assert_not_called()
        self.assertEqual(self.device.mock_calls[-1], call.stop())

    def test_distinct_transport_and_dispatch_evidence(self):
        pair = "KTM_TCP native TX RX\n"
        dispatch = "KTM_FRAME native dispatch"
        for incomplete in (pair, pair * 2, pair + dispatch):
            with self.assertRaises(RuntimeError):
                app.verify_tcp_log(incomplete)
        app.verify_tcp_log(pair + pair + dispatch)

    def test_framing_across_gates(self):
        self.device.start_since = "100.000"
        self.device.since = "125.000"
        self.device.pid = "42"
        self.device.shell.return_value = "KTM_FRAME compare TX\nKTM_FRAME compare RX"
        app.Tablet.verify_framing(self.device, "compare")
        self.device.shell.assert_called_once_with("logcat", "-d", "-T", "100.000", "--pid=42", "-s", "godot")
        with self.assertRaises(RuntimeError):
            app.Tablet.verify_framing(self.device, "native")
        with self.assertRaises(RuntimeError):
            app.Tablet.verify_framing(self.device, "compare", True)
        self.device.shell.return_value += "\nKTM_ROUTE compare cells"
        app.Tablet.verify_framing(self.device, "compare", True)
        self.device.shell.return_value += "\nKTM_ROUTE mismatch cells"
        with self.assertRaises(RuntimeError):
            app.Tablet.verify_framing(self.device, "compare", True)
        self.device.shell.return_value += "\nKTM_FRAME mismatch RX"
        with self.assertRaises(RuntimeError):
            app.Tablet.verify_framing(self.device, "compare")

    def test_success(self):
        app.run(self.device, self.args)
        self.device.stop.assert_called_once_with()
        self.assertEqual(self.device.mock_calls[-1], call.stop())

    def test_start_and_interaction_failures(self):
        for action, error in (("start", TimeoutError()), ("open_bag", AssertionError()),
                              ("verify_perf", KeyboardInterrupt())):
            device = Mock(spec=app.Tablet)
            getattr(device, action).side_effect = error
            with self.assertRaises(type(error)):
                app.run(device, self.args)
            device.stop.assert_called_once_with()

    def test_timeout_signal(self):
        self.device.start.side_effect = lambda *a: app.terminate(signal.SIGTERM, None)
        with self.assertRaises(SystemExit) as result:
            app.run(self.device, self.args)
        self.assertEqual(result.exception.code, 143)
        self.device.stop.assert_called_once_with()

    def test_invalid_install_never_stops_app(self):
        self.device.install.side_effect = RuntimeError()
        with self.assertRaises(RuntimeError):
            app.run(self.device, self.args)
        self.device.stop.assert_not_called()

    def test_cleanup_error_is_visible(self):
        self.device.stop.side_effect = TimeoutError()
        with self.assertRaises(TimeoutError):
            app.run(self.device, self.args)
        self.device.start.side_effect = ValueError("original")
        with contextlib.redirect_stderr(io.StringIO()) as err, self.assertRaisesRegex(ValueError, "original"):
            app.run(self.device, self.args)
        self.assertIn("cleanup failed", err.getvalue())

    def test_only_qa_package_on_expected_model(self):
        tablet = app.Tablet("test-tablet")
        tablet.adb = Mock(side_effect=[b"other"])
        with self.assertRaises(RuntimeError):
            tablet.stop()
        self.assertEqual(tablet.adb.call_count, 1)
        tablet.adb = Mock(side_effect=[b"SM-X236B", b"", b""])
        tablet.stop()
        self.assertEqual(tablet.adb.call_args_list[1], call("shell", "am", "force-stop", "org.wayfarerlab.audit"))
        self.assertEqual(tablet.cmd, ["adb", "-s", "test-tablet"])


    @patch("tablet_smoke.time.sleep")
    def test_still_running_is_a_failure(self, sleep):
        tablet = app.Tablet("test-tablet")
        tablet.adb = Mock(side_effect=[b"SM-X236B", b""] + [b"123"] * 10)
        with self.assertRaisesRegex(RuntimeError, "still running"):
            tablet.stop()

    def test_pid_check_error_is_visible(self):
        tablet = app.Tablet("test-tablet")
        tablet.adb = Mock(side_effect=[b"SM-X236B", b"", TimeoutError()])
        with self.assertRaises(TimeoutError):
            tablet.stop()
        self.assertEqual(tablet.adb.call_args.args, ("shell", f"pidof {app.PACKAGE} || test $? -eq 1"))


if __name__ == "__main__":
    unittest.main()
