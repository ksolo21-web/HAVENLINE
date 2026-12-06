"""Isolated stress of proposed in-game stock loss; never mutates real stock."""
from dataclasses import replace
from itertools import product
import unittest

from danger_lab import Event, Snapshot, propose_loss


class LossSequenceBounds(unittest.TestCase):
    def test_cumulative_proposals_never_spend_into_the_objective(self):
        sequences = 0
        proposed_events = 0
        positive = 0
        for exposed, carried, protected, objective, harvest, bill in product(
            (0, 33, 200), (0, 4, 180), (0, 60), (0, 60, 250), (0, 19, 1000), (0, 39, 1600)
        ):
            s = Snapshot(True, exposed, carried, protected, objective, harvest, 0, bill, 0)
            accepted = {}
            sequences += 1
            for i, bucket in enumerate(("exposed_stock", "carried", "exposed_stock", "carried")):
                if i == 2:
                    # Simulate an explicit new session without erasing prior level losses.
                    s = replace(s, session_losses=0)
                e = Event(f"fixture_sequence_{i}", "scavengers", "wood", bucket, 60)
                w = propose_loss(s, e, accepted)
                n = w.accepted_units
                proposed_events += 1
                positive += n > 0
                total = s.exposed_stock + s.carried + s.protected_stock
                with self.subTest(sequence=sequences, event=i):
                    self.assertFalse(w.would_apply)
                    self.assertGreaterEqual(n, 0)
                    self.assertLessEqual(n, min(e.requested, getattr(s, bucket)))
                    # Check products rather than reusing model's integer rounding implementation.
                    self.assertLessEqual((s.session_losses + n) * 20, s.session_harvest)
                    self.assertLessEqual((s.level_losses + n) * 40, s.level_bill)
                    self.assertGreaterEqual(total - n, min(total, objective))
                    if bucket == "exposed_stock":
                        self.assertLessEqual(n * 100, max(0, s.exposed_stock - objective) * 3)
                    else:
                        self.assertLessEqual(n * 4, s.carried)
                    accepted[e.id] = w
                    # Only the harness advances its counters; the proposal remains inert.
                    s = replace(s, **{bucket: getattr(s, bucket) - n},
                                session_losses=s.session_losses + n, level_losses=s.level_losses + n)
                    self.assertIs(propose_loss(replace(s, active=False), e, accepted), w)
                    self.assertEqual(s.protected_stock, protected)
        self.assertEqual((sequences, proposed_events), (486, 1944))
        self.assertGreater(positive, 0)
        print(f"Stock loss fixture: {sequences} sequences, {proposed_events} proposals, {positive} positive")


if __name__ == "__main__":
    unittest.main()
