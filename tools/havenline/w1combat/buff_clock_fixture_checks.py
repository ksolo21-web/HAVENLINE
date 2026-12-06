"""Offline buff-clock and actor projection fixture; no purchase or runtime hooks."""
import argparse
from dataclasses import dataclass, field
from fractions import Fraction
import hashlib
import json
from pathlib import Path
import unittest

PLOT_SHA = "467639c24236a48a701093b0fdc42a836637d3c09cc7ccc97c091504bee7ef15"
LINES = ("attack", "hp", "defense")
ACTORS = ("player", "survivors", "pets", "camp_sites", "watchtowers")


@dataclass
class ActiveFixture:
    rows: dict
    tiers: dict
    tick: int = 0
    brews: dict = field(default_factory=dict)

    def advance(self, seconds, active):
        if type(seconds) is not int or seconds < 0 or type(active) is not bool:
            raise ValueError("invalid fixture clock")
        if active:
            self.tick += seconds

    def observe_mock_brew(self, line, size, verified):
        if verified is not True or line not in LINES:
            return False
        row = next((x for x in self.rows[line]["brews"] if x["size"] == size), None)
        if row is None:
            return False
        current = self.brews.get(line)
        if current and self.tick < current[1] and current[0] != size:
            return False  # Non-identical overlapping replacement is not decided here.
        self.brews[line] = (size, self.tick + row["active_minutes"] * 60, row["bonus_percent"])
        return True

    def effective(self, actor):
        if actor not in ACTORS:
            raise ValueError("unknown fixture actor")
        stats = {}
        for line in LINES:
            brew = self.brews.get(line)
            stats[line] = Fraction(self.tiers[line] + (brew[2] if brew and self.tick < brew[1] else 0), 100)
        if actor == "watchtowers":
            # Only attack exclusion is asserted; no extra tower-specific stats.
            return {"attack": Fraction(0)}
        if actor == "camp_sites":
            stats = {k: (Fraction(0) if k == "attack" else v / 2) for k, v in stats.items()}
        stats["defense"] = min(stats["defense"], Fraction(3, 5))
        return stats


def suite(pack):
    raw = (pack / "buff_plots.json").read_bytes()
    if hashlib.sha256(raw).hexdigest() != PLOT_SHA:
        raise ValueError("exact approved buff-plots bytes required")
    data = json.loads(raw)
    expected = data["effects"]
    if not (expected["camp_site_hp_and_defense_fraction"] == "0.5"
            and expected["damage_taken_reduction_cap_percent"] == 60
            and expected["permanent_plus_brew_additive"] and expected["one_brew_per_line"]
            and expected["repeat_same_brew_refreshes_no_stack"]):
        raise ValueError("fixture assumptions no longer match approved source")
    rows = data["lines"]

    class BuffChecks(unittest.TestCase):
        def model(self):
            return ActiveFixture(rows, {line: rows[line]["tiers"][-1]["bonus_percent"] for line in LINES})

        def test_exact_expiry_and_offline_hold_for_each_authored_brew(self):
            for line in LINES:
                for brew in rows[line]["brews"]:
                    with self.subTest(line=line, size=brew["size"]):
                        m = self.model()
                        base = m.effective("player")[line]
                        self.assertTrue(m.observe_mock_brew(line, brew["size"], True))
                        m.advance(brew["active_minutes"] * 60 - 1, True)
                        expected = base + Fraction(brew["bonus_percent"], 100)
                        self.assertEqual(m.effective("player")[line], expected)
                        m.advance(72 * 60 * 60, False)
                        self.assertEqual(m.effective("player")[line], expected)
                        m.advance(1, True)
                        self.assertEqual(m.effective("player")[line], base)

        def test_same_brew_refreshes_not_stacks(self):
            for line in LINES:
                with self.subTest(line=line):
                    m = self.model()
                    self.assertTrue(m.observe_mock_brew(line, "short", True))
                    effect = m.effective("player")
                    m.advance(899, True)
                    self.assertTrue(m.observe_mock_brew(line, "short", True))
                    self.assertEqual(m.effective("player"), effect)
                    self.assertFalse(m.observe_mock_brew(line, "long", True))
                    self.assertEqual(m.effective("player"), effect)
                    m.advance(899, True)
                    self.assertEqual(m.effective("player"), effect)
                    m.advance(1, True)
                    self.assertEqual(m.effective("player"), self.model().effective("player"))

        def test_same_full_effect_for_player_survivors_and_pets_and_half_for_structure(self):
            m = self.model()
            for line in LINES:
                self.assertTrue(m.observe_mock_brew(line, "long", True))
            full = {"attack": Fraction(65, 100), "hp": Fraction(76, 100), "defense": Fraction(38, 100)}
            for actor in ACTORS[:3]:
                self.assertEqual(m.effective(actor), full)
            self.assertEqual(m.effective("camp_sites"), {"attack": 0, "hp": Fraction(38, 100), "defense": Fraction(19, 100)})
            self.assertEqual(m.effective("watchtowers"), {"attack": 0})

        def test_hard_defense_cap_stays_separate_from_authored_strength(self):
            # Synthetic effective input to exercise the cap; not a sellable tier.
            m = ActiveFixture(rows, {"attack": 0, "hp": 0, "defense": 55})
            self.assertTrue(m.observe_mock_brew("defense", "long", True))
            self.assertEqual(m.effective("player")["defense"], Fraction(60, 100))
            self.assertEqual(m.effective("camp_sites")["defense"], Fraction(375, 1000))

        def test_unverified_or_malformed_input_cannot_replace_effect(self):
            m = self.model()
            self.assertTrue(m.observe_mock_brew("attack", "medium", True))
            effect = m.effective("player")
            for line, size, verified in [("attack", "medium", 1), ("shield", "short", True),
                                          ("attack", "forever", True), ("hp", "long", False)]:
                self.assertFalse(m.observe_mock_brew(line, size, verified))
            for seconds, active in [(-1, True), (True, True), (1, 1)]:
                with self.assertRaises(ValueError):
                    m.advance(seconds, active)
            self.assertEqual(m.effective("player"), effect)

    return unittest.defaultTestLoader.loadTestsFromTestCase(BuffChecks)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--pack", type=Path, required=True)
    args = parser.parse_args()
    result = unittest.TextTestRunner(verbosity=2).run(suite(args.pack))
    raise SystemExit(0 if result.wasSuccessful() else 1)
