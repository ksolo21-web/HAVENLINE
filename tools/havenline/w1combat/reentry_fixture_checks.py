"""Source-pinned mock re-entry checks. No game, timer, save system, or server."""
import argparse
import json
from pathlib import Path
import tempfile
import unittest

from combat_lab import (
    Refusal, authored_preview, load_source, resume_fixture, ticket_fixture,
    witness_digest,
)


def check_suite(pack):
    class ReentryFixtureChecks(unittest.TestCase):
        @classmethod
        def setUpClass(cls):
            cls.source = load_source(pack)

        def new_mock(self, ordinal, seed=0):
            return ticket_fixture(
                self.source, level=ordinal,
                stats={"effective_attack_bonus": 0, "effective_hp_bonus": 0,
                       "effective_defense_reduction": 0},
                fixture_capability="normal_fixture", raid_id=f"fixture_reentry_l{ordinal}",
                seed=seed, active_tick=300, paid_sides=frozenset(),
            )

        def test_unmodified_mock_remains_inert_at_zero_state_and_file_reentry(self):
            for level, roster in (
                (1, {"alpha": 1, "wolf": 2}), (2, {"alpha": 1, "wolf": 2}),
                (3, {"alpha": 1, "wolf": 2}), (4, {"alpha": 1, "wolf": 2}),
                (5, {"alpha": 1, "raider": 1, "wolf": 1}),
            ):
                with self.subTest(level=level), tempfile.TemporaryDirectory() as tmp:
                    initial = self.new_mock(level)
                    identity = witness_digest(initial)
                    save_like_file = Path(tmp) / "mock-only.json"
                    save_like_file.write_bytes(initial)
                    # Resume uses persisted bytes only; no simulated elapsed/wall time
                    # and no fixture claiming to be an actual runtime pause handler.
                    for _ in range(2):
                        resumed = resume_fixture(save_like_file.read_bytes(), identity)
                        self.assertEqual(resumed, initial)
                        result = json.loads(resumed)
                        self.assertEqual(result["roster"], roster)
                        self.assertEqual(result["sides"], ["E"])
                        self.assertEqual((result["active_tick"], result["warn_at"],
                                          result["reveal_at"]), (300, 0, 240))
                        self.assertEqual((result["power"], result["threat"]), ("1", "1"))
                        self.assertEqual(result["status"], "fixture_only")
                        self.assertIs(result["enabled"], False)

        def test_missing_or_different_mock_does_not_pick_replacement_roster(self):
            expected = witness_digest(self.new_mock(1))
            for bad in (b"", self.new_mock(1, seed=1), self.new_mock(5)):
                with self.subTest(bad_size=len(bad)):
                    with self.assertRaisesRegex(Refusal, "do not reroll"):
                        resume_fixture(bad, expected)

        def test_held_authored_selector_stays_preview_only_across_fresh_loads(self):
            for level, reason in ((10, "l10_post_mr_normal_held"),
                                  (11, "insufficient_sides_normalization_unset"),
                                  (27, "swap_rng_policy_held")):
                with self.subTest(level=level):
                    before = authored_preview(self.source, level)
                    after = authored_preview(load_source(pack), level)
                    self.assertEqual(before, after)
                    self.assertIn(reason, after["holds"])
                    self.assertIs(after["enabled"], False)
                    with self.assertRaisesRegex(Refusal, "no fallback"):
                        self.new_mock(level)

    return unittest.defaultTestLoader.loadTestsFromTestCase(ReentryFixtureChecks)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--pack", required=True, type=Path)
    args = parser.parse_args()
    result = unittest.TextTestRunner(verbosity=2).run(check_suite(args.pack))
    raise SystemExit(0 if result.wasSuccessful() else 1)
