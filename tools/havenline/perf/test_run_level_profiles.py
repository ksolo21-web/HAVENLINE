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


def sample(level=1, preset="Ultra", screen="cover", scenario="opening"):
    width, height = perf.SCREENS[screen]
    metrics = {m: 10 for m in perf.METRICS}
    row = {"ordinal": level, "preset": preset, "width": width, "height": height,
            "renderer": "llvmpipe (unit test)", "seed": 113000 + level, "metrics": metrics,
            "rendered_frames": 60,
            "route": dict.fromkeys(("walk", "chop", "mine", "carry", "payment", "camera", "counter",
                                    "conveyor", "raid"), True)}
    if scenario == "paid-camp":
        row.update(scenario=scenario, rendered_frames=16, route={"camera": True, "counter": True, "conveyor": True},
                   evidence={"source_version":17, "loaded_version":18, "lane":"wood", "stock_before":4, "stock_after":3, "flight_progress":.4,
                             "moving_flight_draws":4, "customer_order":1, "customer_travel_m":.7,
                             "served_after":2, "served_before":1, "active_queue_draws":2,
                             "camera_travel_m":.9, "camera_zoom_before":1, "camera_zoom_after":1.5})
    return row


def measured():
    report = {"version": 1, "registered_levels": [1], "cells": {}}
    for preset, screen, scenario in itertools.product(perf.PRESETS, perf.SCREENS, perf.scenarios(1)):
        samples = [sample(1, preset, screen, scenario) for _ in range(3)]
        report["cells"][perf.cell_key(1, preset, screen, scenario)] = {
            "ordinal": 1, "preset": preset, "screen": screen, "scenario": scenario, "samples": samples,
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

    def test_route_failure_reports_only_known_check_names(self):
        row = sample(level=2)
        row["route"]["payment"] = False
        row["route"]["counter"] = "locked at this start"
        row["route"]["private-save-value"] = False
        del row["route"]["mine"]
        program = f"print({('PERF_SAMPLE ' + json.dumps(row))!r}); raise SystemExit(1)"
        with tempfile.TemporaryDirectory() as directory, self.assertRaises(ValueError) as caught:
            perf.engine_run([sys.executable, "-c", program], Path(directory), "PERF_SAMPLE ", 5)
        self.assertIn("missing or false route checks: mine, payment", str(caught.exception))
        self.assertNotIn("private-save-value", str(caught.exception))
        self.assertNotIn("locked at this start", str(caught.exception))

    def test_diagnostics_report_safe_fingerprints_and_phase_without_raw_text(self):
        log = ("ERROR: Wrong type of RID raw-private-value\n"
               "   at: action (/private/directory/mesh_storage.cpp:19)\n"
               "   GDScript backtrace (most recent call first):\n"
               "       [0] untrusted_label (res://tests/field_art.gd:81)\n"
               "PERF_SAMPLE {}\n"
               "ERROR: leaked 1 RID, raw-secret\n"
               "   at: shutdown (/sensitive/path/dummy.cpp:92)\n")
        count, text = perf.engine_diagnostics(log, "PERF_SAMPLE ")
        self.assertEqual(count, 2)
        self.assertIn("wrong-rid-type/before-sample mesh_storage.cpp:19,field_art.gd:81", text)
        self.assertIn("rid-leak/after-sample dummy.cpp:92", text)
        for private in ("raw-", "private", "sensitive", "untrusted", "res://", "directory"):
            self.assertNotIn(private, text)

    def test_mixed_worker_calibration_requires_a_paired_wall_reference(self):
        self.cell.update(mixed_workers=True, host_key=None, sample_sources=["job-A", "job-B", "job-B"])
        limits = perf.baseline(self.report)
        self.assertEqual(limits["cells"][self.key]["wall_reference_mode"], "paired-only")
        self.assertEqual(perf.compare(self.cell, limits, self.key)["wall_p50_ms"]["status"], "UNCALIBRATED")
        candidate = copy.deepcopy(self.cell)
        candidate.update(mixed_workers=False, host_key="c" * 64)
        reference = {"cells":{self.key:candidate}}
        self.assertEqual(perf.compare(candidate, limits, self.key, reference)["wall_p50_ms"]["status"], "PASS")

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

    def test_extension_preserves_the_reviewed_cells(self):
        calibration = copy.deepcopy(self.report)
        calibration["cells"].pop(self.key)
        reviewed = {**self.budget, "cells": {self.key: self.budget["cells"][self.key]}}
        combined = perf.baseline(calibration, reviewed)
        self.assertEqual(combined["cells"], self.budget["cells"])
        self.assertEqual(list(reviewed["cells"]), [self.key])
        with self.assertRaisesRegex(ValueError, "only for missing cells"):
            perf.baseline(self.report, reviewed)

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

    def test_paid_camp_prevents_false_coverage(self):
        actual = sample(scenario="paid-camp")
        perf.check_sample(actual, 1, "Ultra", "cover", "paid-camp")
        self.assertNotIn("scenario", sample())
        for key, value in (("scenario", "opening"), ("route", {"counter": True}),
                           ("rendered_frames", 60), ("evidence", {})):
            with self.subTest(key=key), self.assertRaises(ValueError):
                perf.check_sample({**actual, key:value}, 1, "Ultra", "cover", "paid-camp")
        for key, value in (("source_version", 18), ("loaded_version",17), ("stock_after", 4), ("flight_progress", 0),
                           ("moving_flight_draws",1), ("customer_travel_m", 0), ("served_after",1),
                           ("camera_zoom_after",1), ("camera_travel_m",.01)):
            broken = copy.deepcopy(actual)
            broken["evidence"][key] = value
            with self.subTest(key=key), self.assertRaises(ValueError):
                perf.check_sample(broken, 1, "Ultra", "cover", "paid-camp")
        with self.assertRaisesRegex(ValueError, "scenario mismatch"):
            perf.check_sample(actual, 1, "Ultra", "cover")
        self.assertEqual(perf.scenarios(2), ("opening",))

    def test_paid_camp_stages_original_envelope_bytes(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            path = root / "tests/fixtures/camp_hud_paid.json"
            path.parent.mkdir(parents=True)
            payload = json.dumps({"version":17,"settlement":{"level":1}})
            envelope = json.dumps({"format":1,"payload":payload,"sha256":hashlib.sha256(payload.encode()).hexdigest()}, indent=2)+"\n"
            path.write_text(envelope)
            profile = root / "private"
            profile.mkdir()
            perf.stage_fixture(root, 1, profile, "paid-camp")
            self.assertEqual((profile / "field-inventory-v1.json").read_text(), envelope)
            with self.assertRaisesRegex(ValueError, "unavailable"):
                perf.stage_fixture(root, 2, profile, "paid-camp")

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
