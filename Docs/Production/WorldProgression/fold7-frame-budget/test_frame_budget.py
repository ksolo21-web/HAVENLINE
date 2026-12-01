from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

from frame_budget import timing

H = "frame,time_from_control_ms,frame_ms\n"


class TestFrameBudget(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.path = Path(self.temp.name) / "frames.csv"

    def rows(self, s):
        self.path.write_text(H + s)
        return timing(self.path)

    def test_equal_boundaries_pass_cap_budget_is_report_only(self):
        r = self.rows("0,16.6667,16.6667\n1,66.6667,50.000\n")
        self.assertEqual((r["result"], r["over_16_6667_ms"], r["share_over_16_6667_ms"], r["over_50_000_ms"]), ("HARD_FRAME_CAP_PASS", 1, "0.5", 0))
        self.assertIn("physical-device acceptance", r["not_verified"])

    def test_one_frame_over_hard_cap_fails(self):
        r = self.rows("0,16.6668,16.6668\n1,66.6678,50.001\n")
        self.assertEqual((r["result"], r["over_16_6667_ms"], r["over_50_000_ms"]), ("HARD_FRAME_CAP_FAIL", 2, 1))

    def test_missing_duplicate_or_gapped_frame_is_invalid(self):
        for s in [
            "0,12,12\n2,24,12\n",
            "0,12,12\n0,24,12\n",
            "0,12,12\n1,30,12\n",
            "0,15,12\n",
            "0,12,12\n1,11,1\n",
        ]:
            with self.subTest(s=s), self.assertRaises(ValueError):
                self.rows(s)

    def test_nonfinite_or_nonpositive_is_invalid(self):
        for s in ["0,NaN,12\n", "0,12,Infinity\n", "0,12,0\n", "0,-12,-12\n", "0,12,bad\n"]:
            with self.subTest(s=s), self.assertRaises(ValueError):
                self.rows(s)

    def test_shape_and_empty(self):
        for s in ["", "0,12\n", "0,12,12,12\n"]:
            with self.subTest(s=s), self.assertRaises(ValueError):
                self.rows(s)
        self.path.write_text("bad,bad,bad\n0,12,12\n")
        with self.assertRaises(ValueError):
            timing(self.path)

    def test_time_rounding_not_a_frame_gap(self):
        self.assertEqual(self.rows("0,16.666,16.667\n1,33.333,16.667\n")["frames"], 2)

    def test_cli_exit_codes(self):
        cli = str(Path(__file__).with_name("frame_budget.py"))
        for s, status in [("0,12,12\n", 0), ("0,51,51\n", 1), ("0,52,51\n", 2)]:
            with self.subTest(status=status):
                self.path.write_text(H + s)
                proc = subprocess.run([sys.executable, cli, str(self.path)], capture_output=True, check=False)
                self.assertEqual(proc.returncode, status, proc.stdout)


if __name__ == "__main__":
    unittest.main()
