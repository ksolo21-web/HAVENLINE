import copy
import tempfile
import unittest
from pathlib import Path
from topology_preview import Position, load_contract, overview

class TopologyPreviewTests(unittest.TestCase):
    def setUp(self):
        self.source = load_contract(Path(__file__).with_name("source.json"))

    def test_round_trip_every_position_from_both_projections(self):
        keys = set()
        for i in range(1,501):
            p = Position.from_ordinal(i)
            self.assertEqual(i,p.ordinal)
            self.assertEqual(p,Position.from_planning_key(p.world_id,p.local_level))
            keys.add((p.world_id,p.local_level))
        self.assertEqual(500,len(keys))

    def test_boundary_not_same_local_level_across_worlds(self):
        self.assertEqual(Position(1,50),Position.from_ordinal(50))
        self.assertEqual(Position(2,1),Position.from_ordinal(51))
        self.assertEqual(Position(10,50),Position.from_ordinal(500))
        self.assertNotEqual(Position(1,1),Position(2,1))

    def test_out_of_range_and_non_integral_inputs_fail_closed(self):
        for value in (True,False,0,-1,501,1.0,"1",None):
            with self.subTest(value=value), self.assertRaises(ValueError):
                Position.from_ordinal(value)
        for pair in ((0,1),(11,1),(1,0),(1,51),(True,1),(1,True),(1,1.0)):
            with self.subTest(pair=pair), self.assertRaises(ValueError):
                Position(*pair)

    def test_legacy_id_and_lookalikes_do_not_convert(self):
        for key in ("t12.level.051","world_1","world_00","world_11","World_01","world_01 ",1):
            with self.subTest(key=key), self.assertRaises(ValueError):
                Position.from_planning_key(key,1)

    def test_release_scope_does_not_grant_unlocks(self):
        o = overview(self.source)
        self.assertEqual((50,450),(o["initial_scope_positions"],o["later_scope_positions"]))
        self.assertEqual("T32",o["worlds"][0]["owner"])
        self.assertEqual("T52",o["worlds"][-1]["owner"])
        self.assertTrue(all(not w["runtime_unlock_granted"] for w in o["worlds"]))
        self.assertFalse(o["authoring_coverage_asserted"])

    def test_missing_or_reordered_world_fails(self):
        for edit in (lambda w:w.pop(), lambda w:w.reverse()):
            c=copy.deepcopy(self.source)
            edit(c["worlds"])
            with self.assertRaises(ValueError):
                overview(c)

    def test_owner_range_and_rollout_drift_fail(self):
        for key,value in (("content_owner_task","T12"),("local_level_range",[1,100]),
                          ("derived_campaign_ordinal_range",[50,99]),("delivery","INITIAL_WORLD_RELEASE")):
            c=copy.deepcopy(self.source)
            c["worlds"][1][key]=value
            with self.subTest(key=key), self.assertRaises(ValueError):
                overview(c)

    def test_unreviewed_source_bytes_fail(self):
        with tempfile.TemporaryDirectory() as tmp:
            p=Path(tmp)/"altered.json"
            p.write_bytes(Path(__file__).with_name("source.json").read_bytes()+b"\n")
            with self.assertRaises(ValueError):
                load_contract(p)

if __name__ == "__main__":
    unittest.main()
