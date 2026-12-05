"""Offline World 1 mock checks for candidate sides, paid receipts and held selection."""
import argparse
from itertools import combinations
from pathlib import Path
import unittest

from combat_lab import Refusal, admitted_sides, authored_preview, load_source, ticket_fixture


# Independent reading of the pinned raid_bands.json offer, candidate and grace
# gates. Threshold is the first admitted level with/without a paid outpost.
THRESHOLDS = {"S": (5, 6, 8), "N": (11, 12, 14), "W": (20, 22, 23)}
VARIANTS = tuple(
    frozenset(paid)
    for count in range(4) for paid in combinations(THRESHOLDS, count)
)
ZERO_STATS = dict.fromkeys(
    ("effective_attack_bonus", "effective_hp_bonus", "effective_defense_reduction"), 0
)


def check_suite(pack):
    class SideGateChecks(unittest.TestCase):
        @classmethod
        def setUpClass(cls):
            cls.source = load_source(pack)

        def test_all_levels_and_paid_sets_obey_candidate_and_grace_gates(self):
            for level in range(1, 51):
                for paid in VARIANTS:
                    with self.subTest(level=level, paid=tuple(sorted(paid))):
                        if any(level < THRESHOLDS[side][0] for side in paid):
                            with self.assertRaisesRegex(Refusal, "before its offer"):
                                admitted_sides(self.source, level, paid)
                            continue
                        want = ("E",) + tuple(
                            side for side, (_, with_receipt, without_receipt) in THRESHOLDS.items()
                            if level >= (with_receipt if side in paid else without_receipt)
                        )
                        self.assertEqual(admitted_sides(self.source, level, paid), want)

        def test_fully_eligible_candidates_cannot_substitute_for_missing_multi_side_policy(self):
            for level in range(11, 51):
                row = authored_preview(self.source, level)
                self.assertIs(row["enabled"], False)
                self.assertIn("insufficient_sides_normalization_unset", row["holds"])
                for paid in VARIANTS:
                    if any(level < THRESHOLDS[side][0] for side in paid):
                        continue
                    with self.subTest(level=level, paid=tuple(sorted(paid))):
                        with self.assertRaisesRegex(Refusal, "no fallback"):
                            ticket_fixture(
                                self.source, level=level, stats=ZERO_STATS,
                                fixture_capability="normal_fixture", raid_id="fixture_side_gate",
                                seed=0, active_tick=300, paid_sides=paid,
                            )

    return unittest.defaultTestLoader.loadTestsFromTestCase(SideGateChecks)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--pack", required=True, type=Path)
    args = parser.parse_args()
    result = unittest.TextTestRunner(verbosity=2).run(check_suite(args.pack))
    raise SystemExit(0 if result.wasSuccessful() else 1)
