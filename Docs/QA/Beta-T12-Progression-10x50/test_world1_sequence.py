import unittest

from world1_sequence import EDGES, PROPOSED, inversions, positions


class SequenceAudit(unittest.TestCase):
    def test_existing_draft_inverts_five_known_prerequisites(self):
        self.assertEqual(set(inversions(range(1, 51))), {(4, 2), (12, 9), (9, 8), (9, 6), (8, 6)})

    def test_proposal_preserves_all_outcomes_and_reviewed_edges(self):
        self.assertEqual(len(positions(PROPOSED)), 50)
        self.assertEqual(len(set(EDGES)), 18)
        self.assertEqual(inversions(PROPOSED), [])
        self.assertEqual(PROPOSED[17:], tuple(range(18, 51)))

    def test_backwards_sale_or_warehouse_approach_is_detected(self):
        order = list(PROPOSED)
        for first, second in [(8, 6), (2, 4)]:
            changed = order.copy()
            a, b = changed.index(first), changed.index(second)
            changed[a], changed[b] = changed[b], changed[a]
            self.assertTrue(inversions(changed))

    def test_invalid_sequences_rejected(self):
        for sample in [PROPOSED[:-1], PROPOSED[:-1] + (49,), PROPOSED[:-1] + (51,), (True,) + PROPOSED[1:]]:
            with self.subTest(sample=sample), self.assertRaises(ValueError):
                positions(sample)
