import contextlib
import copy
import hashlib
import io
import itertools
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest import mock

import run_level_profiles as perf


def sample(level=1, preset="Ultra", screen="cover"):
    width, height = perf.SCREENS[screen]
    metrics = {m: 10 for m in perf.METRICS}
    return {"ordinal": level, "preset": preset, "width": width, "height": height,
            "renderer": "llvmpipe (unit test)", "seed": 113000 + level, "metrics": metrics,
            "rendered_frames": 60,
            "route": dict.fromkeys(("walk", "chop", "mine", "carry", "payment", "camera", "counter",
                                    "conveyor", "raid"), True)}


def measured():
    report = {"version": 1, "registered_levels": [1], "cells": {}}
    for preset, screen in itertools.product(perf.PRESETS, perf.SCREENS):
        samples = [sample(1, preset, screen) for _ in range(3)]
        report["cells"][perf.cell_key(1, preset, screen)] = {
            "ordinal": 1, "preset": preset, "screen": screen, "samples": samples,
            "host_key": "b" * 64, "spread": perf.summarize(samples)}
    return report


class ProfileComparison(unittest.TestCase):
    def setUp(self):
        self.report = measured()
        self.budget = perf.baseline(self.report)
        self.key = perf.cell_key(1, "Ultra", "cover")
        self.cell = self.report["cells"][self.key]

    def test_pass(self):
        rows = perf.compare(self.cell, self.budget, self.key)
        self.assertEqual({r["status"] for r in rows.values()}, {"PASS"})
        self.assertEqual(rows["draw_calls"]["margin"], 3)

    def test_engine_error_with_zero_exit_rejected(self):
        with tempfile.TemporaryDirectory() as directory, self.assertRaisesRegex(ValueError, "1 engine errors"):
            perf.engine_run([sys.executable, "-c", "print('ERROR: failure'); print('PERF_LEVELS [1]')"],
                            Path(directory), "PERF_LEVELS ", 5)

    def test_deadline_stops_xvfb_style_child_process(self):
        # A grandchild retains the stdout pipe after its launcher exits. Killing only the
        # immediate process would block communicate() until this sleeping child exits.
        code = "import subprocess,sys; subprocess.Popen([sys.executable,'-c','import time;time.sleep(4)'])"
        with tempfile.TemporaryDirectory() as directory, self.assertRaisesRegex(ValueError, "deadline"):
            perf.engine_run([sys.executable, "-c", code], Path(directory), "PERF_LEVELS ", .1)

    def test_warn_only_above_eighty_percent(self):
        self.budget["cells"][self.key]["absolute_limits"]["draw_calls"] = 15
        self.cell["spread"]["draw_calls"]["max"] = 12
        self.assertEqual(perf.compare(self.cell, self.budget, self.key)["draw_calls"]["status"], "PASS")
        self.cell["spread"]["draw_calls"]["max"] = 13
        self.assertEqual(perf.compare(self.cell, self.budget, self.key)["draw_calls"]["status"], "WARN")

    def test_hard_breach_is_nonzero_via_cli(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            self.budget["cells"][self.key]["absolute_limits"]["draw_calls"] = 1
            (root / "measure.json").write_text(json.dumps(self.report))
            (root / "budget.json").write_text(json.dumps(self.budget))
            args = ["perf", "--from-report", str(root / "measure.json"), "--budget", str(root / "budget.json"),
                    "--output", str(root / "out")]
            with mock.patch.object(sys, "argv", args), contextlib.redirect_stdout(io.StringIO()):
                self.assertEqual(perf.main(), 1)
            self.assertIn("BREACH", (root / "out/perf-report.md").read_text())
            row = json.loads((root / "out/perf-report.json").read_text())["cells"][self.key]["comparison"]["draw_calls"]
            self.assertEqual(row["margin"], -9)

    def test_missing_level(self):
        with self.assertRaisesRegex(ValueError, "missing budget for W1-L02"):
            perf.compare(self.cell, self.budget, perf.cell_key(2, "Ultra", "cover"))

    def test_missing_preset(self):
        self.budget["cells"].pop(self.key)
        with self.assertRaisesRegex(ValueError, "missing budget for W1-L01/Ultra"):
            perf.compare(self.cell, self.budget, self.key)

    def test_missing_screen(self):
        self.budget["cells"].pop(perf.cell_key(1, "Low", "inner"))
        with self.assertRaisesRegex(ValueError, "Low/inner"):
            perf.compare(self.cell, self.budget, perf.cell_key(1, "Low", "inner"))

    def test_malformed_budget(self):
        for bad in (float("nan"), float("inf"), True, -1, "12"):
            with self.subTest(value=bad), self.assertRaisesRegex(ValueError, "malformed budget"):
                self.budget["cells"][self.key]["absolute_limits"]["draw_calls"] = bad
                perf.compare(self.cell, self.budget, self.key)

    def test_missing_metric(self):
        self.budget["cells"][self.key]["absolute_limits"].pop("objects")
        with self.assertRaisesRegex(ValueError, "malformed budget"):
            perf.compare(self.cell, self.budget, self.key)

    def test_uncalibrated_wall_does_not_pass_or_fail_absolute_reference(self):
        self.cell["host_key"] = "c" * 64
        self.cell["spread"]["wall_p95_ms"]["median"] = 900
        result = perf.compare(self.cell, self.budget, self.key)
        self.assertEqual(result["wall_p95_ms"]["status"], "UNCALIBRATED")
        self.assertIsNone(result["wall_p95_ms"]["budget"])
        self.assertEqual(result["objects"]["status"], "PASS")

    def test_same_host_reference_overrides_old_wall_baseline(self):
        reference = copy.deepcopy(self.report)
        reference["cells"][self.key]["spread"]["wall_max_ms"]["median"] = 5
        self.assertEqual(perf.compare(self.cell, self.budget, self.key, reference)["wall_max_ms"]["status"], "BREACH")
        reference["cells"][self.key]["host_key"] = "d" * 64
        with self.assertRaisesRegex(ValueError, "incompatible"):
            perf.compare(self.cell, self.budget, self.key, reference)

    def test_baseline_needs_three_repeats_and_full_matrix(self):
        self.cell["samples"].pop()
        with self.assertRaisesRegex(ValueError, "three"):
            perf.baseline(self.report)
        self.report["cells"].pop(self.key)
        with self.assertRaisesRegex(ValueError, "complete matrix"):
            perf.baseline(self.report)

    def test_zero_draws_primitives_and_bad_percentiles_rejected(self):
        for metric in ("draw_calls", "primitives", "wall_p95_ms"):
            row = sample()
            row["metrics"][metric] = 0
            with self.subTest(metric=metric), self.assertRaises(ValueError):
                perf.check_sample(row, 1, "Ultra", "cover")

    def test_detect_wrong_viewport_renderer_and_route(self):
        row = sample()
        for key, bad in (("height", 1), ("renderer", "Dummy"), ("route", {})):
            broken = {**row, key: bad}
            with self.subTest(key=key), self.assertRaises(ValueError):
                perf.check_sample(broken, 1, "Ultra", "cover")

    def test_fixture_envelope_and_missing_higher_level(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            fixture = perf.fixture_path(root, 2)
            fixture.parent.mkdir(parents=True)
            profile = root / "private"
            profile.mkdir()
            perf.stage_fixture(root, 1, profile)
            self.assertFalse((profile / "field-inventory-v1.json").exists())
            with self.assertRaises(FileNotFoundError):
                perf.stage_fixture(root, 2, profile)
            snapshot = {"version": 18, "settlement": {"level": 2}}
            fixture.write_text(json.dumps(snapshot))
            perf.stage_fixture(root, 2, profile)
            envelope = json.loads((profile / "field-inventory-v1.json").read_text())
            self.assertEqual(envelope["sha256"], hashlib.sha256(envelope["payload"].encode()).hexdigest())
            self.assertEqual(json.loads(envelope["payload"]), snapshot)
            envelope["sha256"] = "0" * 64
            fixture.write_text(json.dumps(envelope))
            with self.assertRaisesRegex(ValueError, "corrupt"):
                perf.stage_fixture(root, 2, profile)

    def test_merge_disjoint_real_measurement_shapes_and_duplicate_rejected(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            args = ["perf", "--measure", "--output", str(root / "out"), "--write-budget", str(root / "budget.json")]
            for index, key in enumerate(self.report["cells"]):
                shard = {**self.report, "cells": {key: self.report["cells"][key]}}
                path = root / f"{index}.json"
                path.write_text(json.dumps(shard))
                args += ["--from-report", str(path)]
            with mock.patch.object(sys, "argv", args), contextlib.redirect_stdout(io.StringIO()):
                self.assertEqual(perf.main(), 0)
            self.assertEqual(json.loads((root / "budget.json").read_text()), self.budget)
            with mock.patch.object(sys, "argv", args + ["--from-report", str(path)]), contextlib.redirect_stderr(io.StringIO()):
                self.assertEqual(perf.main(), 1)

    def test_first_budget_is_exclusive(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            (root / "samples.json").write_text(json.dumps(self.report))
            (root / "budget.json").write_text("preserve")
            args = ["perf", "--from-report", str(root / "samples.json"), "--measure", "--write-budget",
                    str(root / "budget.json"), "--output", str(root / "out")]
            with mock.patch.object(sys, "argv", args), contextlib.redirect_stderr(io.StringIO()):
                self.assertEqual(perf.main(), 1)
            self.assertEqual((root / "budget.json").read_text(), "preserve")


if __name__ == "__main__":
    unittest.main()
