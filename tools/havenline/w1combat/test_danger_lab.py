from dataclasses import replace
import unittest

from combat_lab import Refusal
from danger_lab import Event, Snapshot, Witness, propose_loss, level11_fixture


class DangerLabTests(unittest.TestCase):
    def setUp(self):
        self.s = Snapshot(True, 1000, 100, 0, 100, 2000, 0, 4000, 0)
        self.e = Event("fixture_one", "scavengers", "wood", "exposed_stock", 100)

    def units(self, s=None, e=None, seen=None):
        return propose_loss(s or self.s, e or self.e, seen or {}).accepted_units

    def test_c19_literal_vs_continuity(self):
        literal = {"roaming", "survivor_hunters", "scavengers"}
        self.assertEqual(level11_fixture(keep_guard_continuity=False), literal)
        self.assertEqual(level11_fixture(keep_guard_continuity=True), literal | {"guarded_spots"})
        with self.assertRaisesRegex(Refusal, "C19"):
            level11_fixture(keep_guard_continuity=None)

    def test_event_caps_use_exact_integer_floor(self):
        self.assertEqual(self.units(), 27)
        self.assertEqual(self.units(e=replace(self.e, bucket="carried")), 25)
        self.assertEqual(self.units(s=replace(self.s, carried=3), e=replace(self.e, bucket="carried")), 0)
        self.assertEqual(self.units(s=replace(self.s, exposed_stock=133)), 0)

    def test_full_remaining_objective_protected(self):
        event = replace(self.e, bucket="carried")
        self.assertEqual(self.units(s=replace(self.s, remaining_objective=1099), e=event), 1)
        self.assertEqual(self.units(s=replace(self.s, remaining_objective=1100), e=event), 0)

    def test_session_and_level_caps_independent(self):
        self.assertEqual(self.units(s=replace(self.s, session_losses=96, level_bill=8000, level_losses=96)), 4)
        self.assertEqual(self.units(s=replace(self.s, session_losses=0, level_losses=98)), 2)
        self.assertEqual(self.units(s=replace(self.s, session_harvest=19)), 0)
        self.assertEqual(self.units(s=replace(self.s, level_bill=39)), 0)

    def test_level_history_is_not_reset_with_new_session(self):
        self.assertEqual(self.units(s=replace(self.s, session_harvest=2000, session_losses=0, level_losses=100)), 0)

    def test_no_away_or_protected_stock_writes(self):
        self.assertEqual(self.units(s=replace(self.s, active=False)), 0)
        self.assertEqual(self.units(e=replace(self.e, bucket="protected_stock")), 0)
        self.assertFalse(propose_loss(self.s, self.e, {}).would_apply)

    def test_raw_food_spoilage_only(self):
        event = replace(self.e, danger="spoilage")
        self.assertEqual(self.units(e=event), 0)
        self.assertEqual(self.units(e=replace(event, material="raw_meat")), 27)
        self.assertEqual(self.units(e=replace(event, material="smoked_meat")), 0)
        self.assertEqual(self.units(e=replace(event, material="rubber")), 0)
        self.assertEqual(self.units(e=replace(event, material="raw_meat", bucket="protected_stock")), 0)

    def test_one_replay_proposal_existing_witness(self):
        receipt = propose_loss(self.s, self.e, {})
        retry = propose_loss(replace(self.s, level_losses=100), self.e, {self.e.id: receipt})
        self.assertIs(retry, receipt)
        for e, seen in ((replace(self.e, requested=99), {self.e.id: receipt}), (self.e, {self.e.id: None})):
            with self.subTest(seen=seen), self.assertRaisesRegex(Refusal, "replay conflicts"):
                self.units(e=e, seen=seen)

    def test_replay_rejects_out_of_bounds_authoritative_prior(self):
        paused = Snapshot(False, 0, 0, 0, 1, 0, 0, 1, 0)
        event = replace(self.e, requested=1)
        prior = Witness(event, 999, "proposal_only", True)
        self.assertEqual(self.units(s=paused, e=event), 0)
        with self.assertRaisesRegex(Refusal, "not inert"):
            self.units(s=paused, e=event, seen={event.id: prior})

    def test_replay_rejects_bad_authority_status_and_units(self):
        good = Witness(self.e, 1, "proposal_only")
        for bad, reason in (
            (replace(good, would_apply=0), "not inert"),
            (replace(good, would_apply=None), "not inert"),
            (replace(good, status=[]), "status"),
            (replace(good, status="applied"), "status"),
            (replace(good, accepted_units=True), "units"),
            (replace(good, accepted_units=1.0), "units"),
            (replace(good, accepted_units=-1), "units"),
            (replace(good, accepted_units=self.e.requested + 1), "units"),
            (replace(good, accepted_units=0), "contradicts"),
            (replace(good, status="away_or_paused"), "contradicts"),
        ):
            with self.subTest(bad=bad), self.assertRaisesRegex(Refusal, reason):
                self.units(seen={self.e.id: bad})

    def test_replay_retains_valid_history_after_pause_or_depletion(self):
        prior = propose_loss(self.s, self.e, {})
        later = Snapshot(False, 0, 0, 0, 1, 0, 0, 1, 0)
        self.assertIs(propose_loss(later, self.e, {self.e.id: prior}), prior)

        original_zero = propose_loss(later, self.e, {})
        self.assertIs(propose_loss(self.s, self.e, {self.e.id: original_zero}), original_zero)

    def test_fail_closed_invalid_snapshot_and_event(self):
        for s in (replace(self.s, session_losses=1), replace(self.s, carried=-1), replace(self.s, active=1)):
            with self.subTest(snapshot=s), self.assertRaises(Refusal):
                self.units(s=s)
        for e in (replace(self.e, material="gems"), replace(self.e, danger="roaming"),
                  replace(self.e, id="private_player_id"), replace(self.e, counter_provenance="unknown")):
            with self.subTest(event=e), self.assertRaises(Refusal):
                self.units(e=e)

    def test_next_event_counts_prior_accepted_loss(self):
        a = replace(self.s, session_harvest=500, level_bill=1000)
        accepted = propose_loss(a, self.e, {})
        self.assertEqual(accepted.accepted_units, 25)
        updated = replace(a, exposed_stock=a.exposed_stock-25, session_losses=25, level_losses=25)
        self.assertEqual(self.units(s=updated, e=replace(self.e, id="fixture_two")), 0)


if __name__ == "__main__":
    unittest.main()
