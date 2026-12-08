from collections import Counter
import json
import os
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

import run_level1_suites as runner


EXPECTED = {"status": "expected_fail", "category": "A", "phase": "default",
            "diagnostic": "ERROR: Dummy renderer", "reason": "Open renderer defect",
            "owner_pr": 124, "added_date": "2026-12-02"}


class RunnerTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.project = Path(self.temp.name)
        self.output = self.project / "logs"
        self.write("project.godot", "")
        self.fake = self.write("godot", f"""#!{sys.executable}
import os, sys, time
name = sys.argv[sys.argv.index("--script") + 1]
if name.endswith("qa_fail.gd"):
    raise SystemExit(4)
if name.endswith("qa_json.gd"):
    print('QA {{"failures": ["missing"]}}')
if name.endswith("qa_cleanup_timeout.gd"):
    print('QA {{"failures": ["missing"]}}', flush=True)
    time.sleep(10)
if name.endswith("qa_error.gd"):
    print("ERROR: Dummy renderer", file=sys.stderr)
if name.endswith("qa_parse.gd"):
    print("Parse Error: unexpected token", file=sys.stderr)
if name.endswith("qa_script.gd"):
    print("SCRIPT ERROR: missing node", file=sys.stderr)
if name.endswith("qa_slow_error.gd"):
    print("ERROR: engine failure", file=sys.stderr, flush=True)
    time.sleep(10)
if name.endswith("qa_slow.gd"):
    time.sleep(10)
if name.endswith("qa_env.gd"):
    keep = ("HOME", "XDG_CONFIG_HOME", "XDG_DATA_HOME", "XDG_CACHE_HOME")
    assert 'RUNNER_PRIVATE_CANARY' not in os.environ
    assert all(os.path.isdir(os.environ[key]) for key in keep)
    assert len({{os.environ[key] for key in keep}}) == len(keep)
    assert all(os.environ[key] != "original" for key in keep)
""")
        self.fake.chmod(0o755)

    def write(self, relative, contents):
        path = self.project / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(contents)
        return path

    def execute(self, name, entry=None):
        return runner.run_suite(self.project, name, str(self.fake), self.output, entry or {})

    def test_discovery_follows_standalone_and_inherited_entries(self):
        self.write("qa_first.gd", "extends SceneTree")
        self.write("tests/field_route.gd", "extends SceneTree")
        self.write("tests/qa_inherited.gd", 'extends "res://tests/field_route.gd"')
        self.write("tests/test_relative.gd", 'extends "qa_inherited.gd"')
        self.write("tests/qa_helper.gd", "extends RefCounted")
        self.write("tests/test_missing.gd", 'extends "res://tests/nope.gd"')
        self.write("tests/test_cycle.gd", 'extends "test_cycle.gd"')
        self.write("tests/fixture_fake.gd", "extends Node")
        entries, excluded = runner.discover(self.project)
        self.assertEqual(entries, ["qa_first.gd", "tests/qa_inherited.gd", "tests/test_relative.gd"])
        self.assertIn("RefCounted", excluded["tests/qa_helper.gd"])
        self.assertIn("missing parent", excluded["tests/test_missing.gd"])
        self.assertIn("cyclic", excluded["tests/test_cycle.gd"])
        self.assertIn("helper", excluded["tests/field_route.gd"])
        self.assertIn("helper", excluded["tests/fixture_fake.gd"])

    def test_outcomes_and_raw_status_for_quarantine(self):
        cases = (
            ("qa_pass.gd", {}, "PASS", "PASS", False),
            ("qa_fail.gd", {}, "FAIL", "FAIL", True),
            ("qa_json.gd", {}, "FAIL", "FAIL", True),
            ("qa_error.gd", {}, "ENGINE_ERROR", "ENGINE_ERROR", True),
            ("qa_parse.gd", {}, "ENGINE_ERROR", "ENGINE_ERROR", True),
            ("qa_script.gd", {}, "ENGINE_ERROR", "ENGINE_ERROR", True),
            ("qa_slow.gd", {"timeout_seconds": 1}, "TIMEOUT", "TIMEOUT", True),
            ("qa_error.gd", EXPECTED, "QUARANTINED", "ENGINE_ERROR", False),
        )
        for name, entry, status, raw, unexpected in cases:
            with self.subTest(name=name, entry=entry):
                row = self.execute(name, entry)
                self.assertEqual((row.status, row.raw_status, row.unexpected), (status, raw, unexpected))
                self.assertTrue((self.output / row.log).is_file())

    def test_cold_process_reads_its_writer_and_preserves_early_failure(self):
        self.write("tests/fixtures/camp_hud_paid.json", "paid seed")
        self.fake.write_text(f"""#!{sys.executable}
from pathlib import Path
import sys
args = sys.argv
assert args[args.index("--fixed-fps") + 1] == "60"
profile = Path(next(arg.split("=", 1)[1] for arg in args if arg.startswith("--l1-disposable-profile=")))
assert profile.parent == Path("/tmp") and profile.name.startswith("havenline-l1-v3-")
assert (profile / "L1-DISPOSABLE").read_text().splitlines() == ["HAVENLINE-ALFRED-V3-DISPOSABLE"]
save = profile / "field-inventory-v1.json"
if "--receiver=cold" in args:
    assert save.read_text() == "from writer"
    print("verified cold restart")
else:
    assert save.read_text() == "paid seed"
    save.write_text("from writer")
    print("writer failed a check")
    sys.exit(3)
""")
        row = self.execute("tests/qa_receiving_table.gd")
        self.assertEqual((row.status, row.exit_code), ("FAIL", 3))
        log = (self.output / row.log).read_text()
        self.assertLess(log.index("writer failed"), log.index("verified cold restart"))
        self.assertIn("--receiver=cold | PASS", log)

    def test_missing_fixture_fails_before_launch(self):
        row = self.execute("tests/qa_receiving_table.gd")
        self.assertEqual(row.status, "FAIL")
        self.assertIn("tests/fixtures/camp_hud_paid.json", row.reason)

    def test_timeout_override_accepts_pass_or_clean_timeout(self):
        entry = {"status": "timeout_override", "timeout_seconds": 1}
        cases = (
            ("qa_pass.gd", "PASS", "PASS", False),
            ("qa_slow.gd", "QUARANTINED", "TIMEOUT", False),
            ("qa_fail.gd", "FAIL", "FAIL", True),
            ("qa_error.gd", "ENGINE_ERROR", "ENGINE_ERROR", True),
            ("qa_slow_error.gd", "TIMEOUT", "TIMEOUT", True),
        )
        for name, status, raw, unexpected in cases:
            with self.subTest(name=name):
                row = self.execute(name, entry)
                self.assertEqual((row.status, row.raw_status, row.unexpected), (status, raw, unexpected))

    def test_shard_partition_is_complete_and_disjoint(self):
        paths = [f"tests/qa_{index}.gd" for index in range(100)]
        assigned = Counter(path for index in range(1, 5) for path in paths
                           if runner.shard_member(path, (index, 4)))
        self.assertEqual(assigned, Counter(paths))

    def test_gate_corner_shards_run_every_seed_once_without_splitting_cases(self):
        name = runner.GATE_CORNER_SUITE
        expected = Counter((f"--seed={seed}",) for seed in runner.GATE_SEEDS)
        for shard_count in (1, 4, 35):
            partitions = [runner.suite_scenarios(name, (i, shard_count))
                          for i in range(1, shard_count + 1)]
            observed = Counter(item.modes for rows in partitions for item in rows)
            self.assertEqual(observed, expected)
            self.assertTrue(all(item.marked and item.fixture is None
                                for rows in partitions for item in rows))
            self.assertEqual(sum(bool(rows) for rows in partitions),
                             min(shard_count, len(runner.GATE_SEEDS)))
        self.assertEqual([len(runner.suite_scenarios(name, (i, 4)))
                          for i in range(1, 5)], [8, 8, 8, 8])

    def test_assertion_followed_by_cleanup_timeout_is_a_failure(self):
        for manifest_status in (None, "timeout_override", "expected_fail"):
            with self.subTest(manifest_status=manifest_status):
                entry = {"timeout_seconds": 1}
                if manifest_status is not None:
                    entry["status"] = manifest_status
                row = self.execute("qa_cleanup_timeout.gd", entry)
                self.assertEqual((row.status, row.raw_status, row.unexpected), ("FAIL", "FAIL", True))
                self.assertIn('"missing"', row.reason)
                self.assertIsNone(row.exit_code)
                junit = self.output / "cleanup-timeout.xml"
                runner.write_junit(junit, [row])
                self.assertIn('type="FAIL"', junit.read_text())
                self.assertNotIn("<skipped", junit.read_text())

    def test_stale_manifest_entry_fails_even_when_suite_passed(self):
        self.write("qa_pass.gd", "extends SceneTree")
        manifest = self.write("manifest.json", json.dumps({"entries": {
            "qa_pass.gd": EXPECTED
        }}))
        report = self.project / "summary.json"
        junit = self.project / "junit.xml"
        code = runner.main(["--project", str(self.project), "--manifest", str(manifest),
                            "--godot", str(self.fake), "--out", str(self.output),
                            "--json", str(report), "--junit", str(junit)])
        self.assertEqual(code, 1)
        self.assertEqual(json.loads(report.read_text())["unexpected"], 1)
        self.assertIn("Remove its manifest entry", junit.read_text())

    def test_manifest_requires_category_diagnostic_and_phase(self):
        for key in ("category", "diagnostic", "phase"):
            with self.subTest(key=key):
                missing = EXPECTED.copy()
                del missing[key]
                path = self.write("manifest.json", json.dumps({"entries": {"qa_error.gd": missing}}))
                with self.assertRaises(ValueError):
                    runner.load_manifest(path, ["qa_error.gd"])

    def test_quarantine_rejects_second_diagnostic_or_another_failing_phase(self):
        self.fake.write_text(f"""#!{sys.executable}
import sys
print("ERROR: Dummy renderer")
if "--other" in sys.argv:
    print("ERROR: Additional defect")
""")
        cases = (
            (["--other"], {**EXPECTED, "phase": "--other"}),  # Known phrase plus another error.
            (["", "--restart"], EXPECTED),  # Same error in an unapproved second phase.
        )
        for modes, expected in cases:
            with self.subTest(modes=modes), patch.dict(runner.SCENARIOS, {
                "qa_error.gd": [runner.Scenario(tuple(modes), marked=False)]
            }):
                row = self.execute("qa_error.gd", expected)
                self.assertEqual((row.status, row.unexpected), ("ENGINE_ERROR", True))

    def test_stalled_parser_only_quarantines_matching_diagnostic(self):
        recorded = "SCRIPT ERROR: Parse Error: missing archived preview"
        self.fake.write_text(f"""#!{sys.executable}
import time
print({recorded!r}, flush=True)
time.sleep(20)
""")
        for diagnostic, status in ((recorded, "QUARANTINED"), (recorded + " dependency", "FAIL")):
            with self.subTest(diagnostic=diagnostic):
                row = self.execute("qa_parse.gd", {**EXPECTED, "timeout_seconds": 2, "diagnostic": diagnostic})
                self.assertEqual(row.status, status)
                self.assertIn(recorded, (self.output / row.log).read_text())
                self.assertNotEqual(row.raw_status, "TIMEOUT")

    def test_quarantine_rejects_json_failure_and_timeout(self):
        self.fake.write_text(f"""#!{sys.executable}
print("ERROR: Dummy renderer")
print('QA {{"failures": ["Dummy renderer", "another check"]}}')
""")
        row = self.execute("qa_error.gd", EXPECTED)
        self.assertEqual((row.status, row.unexpected), ("FAIL", True))
        path = self.write("partial.log", "ERROR: Dummy renderer\n")
        for code in (-11, 2):
            self.assertFalse(runner.matches_quarantine(
                EXPECTED, "default", EXPECTED["diagnostic"], code, path))
        for detail in (EXPECTED["diagnostic"], "SCRIPT ERROR: Parse Error: missing class"):
            with self.subTest(detail=detail):
                self.assertFalse(runner.matches_quarantine(
                    {**EXPECTED, "diagnostic": detail}, "default", detail, None, path))

    def test_retired_preview_is_reported_without_launching_godot(self):
        with patch.object(runner, "run_phase", side_effect=AssertionError("retired preview launched")):
            row = self.execute("tests/test_old.gd", {"status": "retired_preview", "reason": "Archived rig"})
        self.assertEqual((row.status, row.raw_status, row.unexpected), ("SKIPPED", "SKIPPED", False))
        report = self.project / "report.xml"
        runner.write_junit(report, [row])
        self.assertIn('skipped message="Archived rig"', report.read_text())

    def test_environment_scrubbing(self):
        with patch.dict(os.environ, {"RUNNER_PRIVATE_CANARY": "hidden", "HOME": "original",
                                    "XDG_CONFIG_HOME": "original"}):
            self.assertEqual(self.execute("qa_env.gd").status, "PASS")


if __name__ == "__main__":
    unittest.main()
