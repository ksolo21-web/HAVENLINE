"""Independently validate the immutable L50 model receipts."""
from collections import Counter
from fnmatch import fnmatchcase
import hashlib
import json
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[3]
FIXTURES = ROOT / "HavenlineLevel1/tests/fixtures/l50_raid_sim"
OBSOLETE = re.compile(r"\b(?:defense\.tower_" + "e|tower_" + "se_standalone|tower_" + "core_standalone)\b")


class RaidReceipts(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.data = json.loads((FIXTURES / "results.json").read_text())

    def test_metadata_and_names(self):
        self.assertEqual(self.data["schema"], "havenline.l50-raid-sim-results.v1")
        calibration = json.loads((FIXTURES / "calibration.json").read_text())
        self.assertEqual(self.data["status"], calibration["status"])
        self.assertEqual(self.data["calibration"], calibration["calibration"])
        self.assertEqual(self.data["input_hashes"], calibration["hashes"])
        for name, digest in self.data["input_hashes"].items():
            self.assertEqual(hashlib.sha256((FIXTURES / (name + ".json")).read_bytes()).hexdigest(), digest)
        for path in FIXTURES.iterdir():
            if path.suffix in (".md", ".json"):
                self.assertIsNone(OBSOLETE.search(path.read_text()), path.name)
            if path.name.startswith("summary_"):
                self.assertEqual(path.read_text().splitlines()[0], self.data["status"])

    def test_grid(self):
        orders = json.loads((FIXTURES / "orders.json").read_text())
        self.assertEqual((len(orders["native"]), len(orders["chains"])), (15, 24))
        self.assertEqual(len(self.data["arm_screen"]["screen"]), 45)
        totals, keys = Counter(), set()
        fields = ("variant", "panel", "ticket_id", "contact", "los", "timing", "help")
        for row in self.data["rows"]:
            key = tuple(row[field] for field in fields)
            self.assertNotIn(key, keys)
            keys.add(key)
            totals[row["variant"]] += 1
            self.assertIn(row["ticket_id"], orders[row["panel"]])
            self.assertEqual(row["floor"], min(row["floors"].values()))
            self.assertEqual(row["time_ms"], sum(row["wave_ms"]))
            self.assertLessEqual(row["time_ms"], 105000)
            self.assertEqual(row["passed"], not row["first_failure"])
            if not row["help"] or row["los"] == "blocked":
                self.assertEqual(row["help_shots"], 0)
        self.assertEqual(set(totals.values()), {39 * 2 * 3 * 2 * 2})
        seeded = Counter((row["seed"], row["ticket_id"]) for row in self.data["seeded"])
        self.assertEqual({seed for seed, _ in seeded}, {0x48617665, 0x42726961, 0x4E6F7274})
        self.assertEqual((len(seeded), set(seeded.values())), (3 * 39, {48}))

    def test_export_exclusions(self):
        preset = ROOT / "tools/havenline/level1/android/export_presets.cfg"
        excludes = re.findall(r'^exclude_filter="([^"]+)"', preset.read_text(), re.M)
        self.assertTrue(excludes)
        for entry in FIXTURES.iterdir():
            path = entry.relative_to(ROOT / "HavenlineLevel1").as_posix()
            for line in excludes:
                self.assertTrue(any(fnmatchcase(path, pattern) for pattern in line.split(",")), path)
