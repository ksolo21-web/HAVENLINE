import json
import unittest
from crash_summary import summarize

APP = "com.havenline.levelonesettlementtrial"


def row(tag, msg, pid=100):
    return f"12-01 05:00:00.000 {pid:5} {pid + 1:5} E {tag:14}: {msg}"


def parse(*rows):
    return summarize("\n".join(rows).encode(), APP)


class TestCrashSummary(unittest.TestCase):
    def test_java_no_raw_details_in_output(self):
        out = parse(
            row("AndroidRuntime", "FATAL EXCEPTION: fabricated-secret-thread"),
            row("AndroidRuntime", f"Process: {APP}, PID: 100"),
            row("AndroidRuntime", "java.lang.NullPointerException: token=DO_NOT_OUTPUT"),
            row("AndroidRuntime", " at made.up.file(A.java:42)"),
        )
        self.assertEqual(out["reports"], [{"kind": "java_fatal", "category": "java_null"}])
        self.assertNotIn("DO_NOT_OUTPUT", json.dumps(out))
        self.assertNotIn("secret", json.dumps(out))
        self.assertNotIn("A.java", json.dumps(out))

    def test_native_subprocess(self):
        out = parse(
            row("DEBUG", "*** *** ***"),
            row("DEBUG", f"pid: 99, tid: 103, name: secret  >>> {APP}:render <<<"),
            row("DEBUG", "signal 11 (SIGSEGV), code 1 (SEGV_MAPERR), fault addr secret"),
        )
        self.assertEqual(out["reports"], [{"kind": "native_signal", "category": "SIGSEGV"}])

    def test_noise_prefix_and_incidental_package_mentions(self):
        out = parse(
            row("AndroidRuntime", "FATAL EXCEPTION: main"),
            row("AndroidRuntime", f"Process: {APP}.other, PID: 100"),
            row("AndroidRuntime", f"java.lang.OutOfMemoryError: mentioned {APP}"),
            row("Game", f"Process: {APP}, PID: 100"),
            row("libc", f"Fatal signal 11, process {APP}"),
        )
        self.assertEqual(out["result"], "NO_MATCHING_CRASH_REPORTS")

    def test_interleaved_fatal_reports_cannot_cross_attribute(self):
        out = parse(
            row("AndroidRuntime", "FATAL EXCEPTION: main", pid=99),
            row("AndroidRuntime", f"Process: {APP}, PID: 100", pid=100),
            row("AndroidRuntime", "java.lang.OutOfMemoryError: synthetic", pid=99),
        )
        self.assertEqual(out["reports"], [])

    def test_native_signal_needs_matching_report_logger_and_boundary(self):
        out = parse(
            row("DEBUG", "*** *** ***", pid=98),
            row("DEBUG", f"pid: 99, tid: 103, name: main  >>> {APP} <<<", pid=98),
            row("DEBUG", "signal 11 (SIGSEGV)", pid=102),
        )
        self.assertEqual(out["reports"], [{"kind": "native_signal", "category": "native_unknown_signal"}])
        self.assertFalse(parse(row("DEBUG", f"pid: 99, tid: 103, name: main  >>> {APP} <<<"))["reports"])

    def test_format_is_explicit(self):
        self.assertEqual(parse("arbitrary content")["result"], "NO_THREADTIME_RECORDS")
        self.assertEqual(parse()["threadtime_rows_parsed"], 0)
        with self.assertRaises(ValueError):
            summarize(b"", "fake package token")


if __name__ == "__main__":
    unittest.main()
