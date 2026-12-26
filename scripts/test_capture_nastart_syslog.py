import io
import sys
import unittest

from capture_nastart_syslog import capture


class CaptureTests(unittest.TestCase):
    def run_capture(self, program, *, seconds=2, max_bytes=1024, should_stop=lambda: False):
        output = io.BytesIO()
        result = capture([sys.executable, "-c", program], output, seconds, max_bytes, should_stop)
        return result, output.getvalue()

    def test_burst_hits_exact_byte_limit_and_stops_child(self):
        report, raw = self.run_capture("import os, time; os.write(1, b'x' * 4096); time.sleep(10)")
        self.assertEqual(report["stopReason"], "byteLimit")
        self.assertEqual(report["bytesWritten"], 1024)
        self.assertEqual(raw, b"x" * 1024)
        self.assertIsNotNone(report["collectorReturnCode"])

    def test_silent_collector_hits_wall_clock_limit(self):
        report, raw = self.run_capture("import time; time.sleep(10)", seconds=0.1)
        self.assertEqual(report["stopReason"], "timeLimit")
        self.assertEqual(raw, b"")
        self.assertIsNotNone(report["collectorReturnCode"])

    def test_early_exit_preserves_output_and_return_code(self):
        report, raw = self.run_capture("import sys; print('disconnected'); sys.exit(4)")
        self.assertEqual(report["stopReason"], "collectorExited")
        self.assertEqual(report["collectorReturnCode"], 4)
        self.assertEqual(raw, b"disconnected\n")

    def test_operator_stop_reaps_child(self):
        report, _ = self.run_capture("import time; time.sleep(10)", should_stop=lambda: True)
        self.assertEqual(report["stopReason"], "operatorStopped")
        self.assertIsNotNone(report["collectorReturnCode"])

    def test_child_ignoring_terminate_is_reaped_after_grace_period(self):
        report, raw = self.run_capture(
            "import os, signal, time; signal.signal(signal.SIGTERM, signal.SIG_IGN); "
            "os.write(1, b'ready'); time.sleep(10)",
            max_bytes=5,
        )
        self.assertEqual(raw, b"ready")
        self.assertEqual(report["stopReason"], "byteLimit")
        self.assertTrue(report["forcedStop"])
        self.assertEqual(report["collectorReturnCode"], -9)


if __name__ == "__main__":
    unittest.main()
