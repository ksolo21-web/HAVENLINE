import json
from pathlib import Path
import tempfile
import unittest

import run_level1_suites as runner


class SaveEvidence(unittest.TestCase):
    def test_cold_phases_and_partial_failure(self):
        with tempfile.TemporaryDirectory() as tmp:
            out = Path(tmp)
            purchase = "qa_field_purchase_scene.gd"
            modes = [mode or "default" for scenario in runner.suite_scenarios(purchase)
                     for mode in scenario.modes]
            self.assertIn("--house-partial-read", modes)
            (out / "purchase.log").write_text("".join(f"=== {m} | PASS | exit 0 ===\n" for m in modes))
            row = dict(case="missing", fixture="L2", outcome="retained", passed=True, finding=True)
            (out / "compat.log").write_text("COMPAT " + json.dumps(row) + "\n")
            (out / "old.log").write_text("COMPAT stale\n")
            runner.save_compat_report(out, [
                runner.Result(purchase, "PASS", "PASS", "", 0, 1, "purchase.log", False),
                runner.Result("tests/qa_save_compat.gd", "FAIL", "FAIL", "", 1, 1, "compat.log", True)])
            cases = json.loads((out / "save-compat.json").read_text())
            self.assertEqual([c["case"] for c in cases[:-2]], ["purchase " + m for m in modes])
            self.assertEqual(cases[-2], row)
            self.assertFalse(cases[-1]["passed"])
            self.assertIn("recovery gap", (out / "save-compat.md").read_text())

    def test_discovered_together(self):
        selected = set(filter(runner.is_save_compat, runner.discover(runner.PROJECT)[0]))
        self.assertTrue({"qa_field_purchase_scene.gd", "tests/qa_save_compat.gd",
                         "tests/qa_save_compat_cloud.gd", "tests/qa_save_compat_cross_pr.gd"} <= selected)
