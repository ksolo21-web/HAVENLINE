"""Source-pinned chapter and Siege Night preview fixture; no wallet or live claims."""
import argparse
from copy import deepcopy
from dataclasses import dataclass, field
from hashlib import sha256
import json
from pathlib import Path
import unittest

PIN = "83d035bf3581522abc495dd26e98625044c23e1f442a9f6cf09cd1ecf7973b48"
LEVELS = (10, 20, 30, 40, 50)


@dataclass(frozen=True)
class MockEvidence:
    # These fields stand in for two independent, already verified sources.
    completed: frozenset[int] = frozenset()
    won: frozenset[str] = frozenset()


@dataclass
class OfflinePreview:
    rows: dict
    seen: set = field(default_factory=set)

    def chest(self, level, evidence):
        if type(level) is not int or level not in self.rows or level not in evidence.completed:
            return None
        row = self.rows[level]
        return self._view(("chest", row["chest_claim_key"]), row["chest_rewards"])

    def mark(self, level, evidence):
        if type(level) is not int or level not in self.rows:
            return None
        siege = self.rows[level]["siege_night"]
        if siege["encounter_id"] not in evidence.won:
            return None
        return self._view(("mark", siege["encounter_id"]), [siege["win_only_reward"]])

    def _view(self, identity, preview):
        replay = identity in self.seen
        self.seen.add(identity)
        return {"replay": replay, "preview": deepcopy(preview)}


def suite(path):
    raw = path.read_bytes()
    if sha256(raw).hexdigest() != PIN:
        raise ValueError("exact approved chapter reward bytes required")
    doc = json.loads(raw)
    rows = {row["completion_level"]: row for row in doc["chapters"]}
    if tuple(rows) != LEVELS or len(doc["chapters"]) != len(LEVELS) or doc["status"] != "DRAFT_NOT_DEPLOYED":
        raise ValueError("chapter identity or status mismatch")
    for level, row in rows.items():
        siege = row["siege_night"]
        if not (row["chest_claim_key"] == f"w1_chest_L{level}" and
                siege["encounter_id"] == f"MR{level}" and siege["free_gems"] == 0 and
                siege["win_only_reward"]["kind"] == "cosmetic" and siege["opt_in"] is True):
            raise ValueError("chapter and cosmetic namespaces must stay separate")

    class ChapterFixtureChecks(unittest.TestCase):
        def test_all_five_chests_match_with_or_without_win(self):
            for level in LEVELS:
                with self.subTest(level=level):
                    for won in (frozenset(), frozenset({f"MR{level}"})):
                        model = OfflinePreview(rows)
                        evidence = MockEvidence(frozenset({level}), won)
                        result = model.chest(level, evidence)
                        self.assertEqual(result, {"replay": False, "preview": rows[level]["chest_rewards"]})
                    self.assertEqual(sum(x["amount"] for x in result["preview"] if x["kind"] == "free_gems"), 3)

        def test_raid_wins_do_not_unlock_chests(self):
            for level in LEVELS:
                model = OfflinePreview(rows)
                won_only = MockEvidence(won=frozenset({f"MR{level}"}))
                self.assertIsNone(model.chest(level, won_only))
                self.assertEqual({x["kind"] for x in model.mark(level, won_only)["preview"]}, {"cosmetic"})
                self.assertIsNone(model.mark(level, MockEvidence(completed=frozenset({level}))))
                self.assertIsNone(model.mark(level, MockEvidence(won=frozenset({"MR999"}))))

        def test_replaying_either_evidence_type_preserves_distinct_preview_identity(self):
            for level in LEVELS:
                model = OfflinePreview(rows)
                both = MockEvidence(frozenset({level}), frozenset({f"MR{level}"}))
                self.assertFalse(model.mark(level, both)["replay"])
                self.assertFalse(model.chest(level, both)["replay"])
                repeated_model = OfflinePreview(rows, set(model.seen))  # Mock recovered identity set only.
                self.assertTrue(repeated_model.mark(level, both)["replay"])
                self.assertTrue(repeated_model.chest(level, both)["replay"])
                self.assertEqual(len(repeated_model.seen), 2)

        def test_pet_sources_and_no_later_world_unlock(self):
            pets = {level: [x["pet_id"] for x in r["chest_rewards"] if x["kind"] == "pet_entitlement"]
                    for level, r in rows.items()}
            self.assertEqual(pets, {10: ["guardian_dog"], 20: [], 30: ["owl"], 40: [], 50: []})
            later = [r for r in rows[50]["chest_rewards"] if r["kind"] == "later_world_token"]
            self.assertEqual(len(later), 1)
            self.assertIs(later[0]["usable_in_world1"], False)
            self.assertEqual(later[0]["redemption"], "later_world_only")
            self.assertEqual(doc["movement_to_later_world"],
                             "Normal earned world guard only; completion reward cannot unlock unreleased worlds")

        def test_five_chests_total_15_gems_siege_adds_none(self):
            model = OfflinePreview(rows)
            evidence = MockEvidence(frozenset(LEVELS), frozenset(f"MR{n}" for n in LEVELS))
            totals = {}
            for kind, observe in [("chest", model.chest), ("mark", model.mark)]:
                totals[kind] = sum(item["amount"] for level in LEVELS for item in observe(level, evidence)["preview"]
                                   if item["kind"] == "free_gems")
            self.assertEqual(totals, {"chest": 15, "mark": 0})

        def test_wrong_level_and_returned_mutation_remain_isolated(self):
            model = OfflinePreview(rows)
            evidence = MockEvidence(frozenset({10}), frozenset({"MR10"}))
            self.assertIsNone(model.chest(20, evidence))
            self.assertIsNone(model.chest("10", evidence))
            self.assertIsNone(model.mark(11, evidence))
            preview = model.chest(10, evidence)["preview"]
            preview[0]["amount"] = -1
            self.assertEqual(model.chest(10, evidence)["preview"], rows[10]["chest_rewards"])

    return unittest.defaultTestLoader.loadTestsFromTestCase(ChapterFixtureChecks)


if __name__ == "__main__":
    argument = argparse.ArgumentParser()
    argument.add_argument("--chapters", type=Path, required=True)
    result = unittest.TextTestRunner(verbosity=2).run(suite(argument.parse_args().chapters))
    raise SystemExit(0 if result.wasSuccessful() else 1)
