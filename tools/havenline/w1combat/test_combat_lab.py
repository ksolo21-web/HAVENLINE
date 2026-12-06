"""Run using --pack PATH with the unmodified, independently validated attachment."""
from __future__ import annotations

import argparse
import hashlib
import json
import shutil
import sys
import tempfile
import unittest
from decimal import Decimal as D, localcontext
from itertools import product
from pathlib import Path

from combat_lab import (
    EXPECTED_MILESTONES, PINS, Refusal, admitted_sides, authored_preview, effective_power,
    load_source, parse_enemy, parse_json, parse_spawn, threat_fixture, ticket_fixture, resume_fixture, witness_digest,
)

PACK = None
STATS = {"effective_attack_bonus": "0.25", "effective_hp_bonus": "0.20", "effective_defense_reduction": "0.4"}
TICKET = {"level": 1, "stats": STATS, "fixture_capability": "normal_fixture", "raid_id": "fixture_intro_1",
          "seed": 20261205, "active_tick": 400, "paid_sides": set()}
# Independent hand-transcribed milestone census; does not read the adapter's source for expected results.
MILESTONES = {
    "MR10": {"alpha": 1, "polar_bear": 1, "raider": 1},
    "MR20": {"alpha": 1, "boss_1": 1, "raider": 2, "shield_raider": 1, "tusk_boar": 1},
    "MR30": {"alpha": 2, "boss_2": 1, "raider": 1, "rival_rifleman": 1, "shield_raider": 2, "tusk_boar": 1},
    "MR40": {"alpha": 2, "boss_3": 1, "raider": 2, "rival_rifleman": 1, "shield_raider": 3, "tusk_boar": 1},
    "MR50": {"alpha": 3, "boss_4": 1, "ice_brute": 1, "raider": 1, "rival_rifleman": 1, "shield_raider": 3},
}
GATES = {
    "wolf": (1, 1), "alpha": (1, 1), "raider": (4, 5), "polar_bear": (9, 10), "shield_raider": (13, 15),
    "giant_elk": (14, None), "pilferer": (9, 25), "frostbeast": (26, 36), "rival_rifleman": (22, 30),
    "rival_leader": (28, 28), "snow_beast": (32, 38), "tundra_stag": (3, None), "tusk_boar": (16, 16),
    "powder_sapper": (27, 27), "ice_brute": (None, 50), "boss_1": (None, 20), "boss_2": (None, 30),
    "boss_3": (None, 40), "boss_4": (None, 50),
}


class LabTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.src = load_source(PACK)
        cls.wolf = parse_json((PACK / "enemies.json").read_bytes())["enemies"][0]

    def test_tampered_input_fails_before_parse(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            for name in PINS:
                shutil.copyfile(PACK / name, root / name)
            with (root / "enemies.json").open("ab") as fh:
                fh.write(b"\n")
            with self.assertRaisesRegex(Refusal, "modified input: enemies.json"):
                load_source(root)

    def test_unknown_enemy_key(self):
        with self.assertRaisesRegex(Refusal, "unknown"):
            parse_enemy(dict(self.wolf, unknown=True))

    def test_bool_is_not_hp(self):
        with self.assertRaisesRegex(Refusal, "integer"):
            parse_enemy(dict(self.wolf, base_hp=True))

    def test_unknown_rig(self):
        with self.assertRaisesRegex(Refusal, "rig"):
            parse_enemy(dict(self.wolf, rig_family="undefined"))

    def test_light_and_heavy_floors(self):
        for k, n in (("light", 7), ("heavy", 17)):
            with self.subTest(k=k), self.assertRaisesRegex(Refusal, "integer"):
                parse_enemy(dict(self.wolf, wind_up_frames_30fps={k: n}))

    def test_duplicate_json_key(self):
        with self.assertRaisesRegex(Refusal, "duplicate"):
            parse_json('{"alpha":1,"alpha":2}')

    def test_nonfinite_json_constant(self):
        with self.assertRaisesRegex(Refusal, "nonfinite"):
            parse_json('{"alpha":NaN}')

    def test_spawn_malformed_record(self):
        with self.assertRaises(Refusal):
            parse_spawn({"level": "1"}, self.src.roster)

    def test_stat_holds(self):
        for eid in ("tusk_boar", "powder_sapper", "ice_brute"):
            with self.subTest(eid=eid):
                e = self.src.roster[eid]
                self.assertEqual((e.hp, e.damage), (None, None))
                self.assertIn("authored_damage_missing", e.holds)
        self.assertEqual((self.src.roster["rival_rifleman"].hp, self.src.roster["rival_rifleman"].damage), (4, 2))
        self.assertEqual((self.src.roster["rival_leader"].hp, self.src.roster["rival_leader"].damage), (9, 4))

    def test_exact_probability_boundaries(self):
        for level, p in [(10, "0"), (11, ".25"), (20, ".25"), (21, ".28"), (25, ".28"),
                         (26, ".28"), (27, ".28"), (28, ".35"), (30, ".35"), (31, ".45"),
                         (40, ".45"), (41, ".40"), (50, ".40")]:
            with self.subTest(level=level):
                self.assertEqual(self.src.spawn[level-1].p2, D(p))
                want = "0" if level < 31 else ".1" if level < 41 else ".3"
                self.assertEqual(self.src.spawn[level-1].p3, D(want))

    def test_paid_outpost_cannot_open_early(self):
        self.assertEqual(admitted_sides(self.src, 5, {"S"}), ("E",))
        self.assertEqual(admitted_sides(self.src, 11, {"N"}), ("E", "S"))
        self.assertEqual(admitted_sides(self.src, 20, {"W"}), ("E", "S", "N"))
        with self.assertRaisesRegex(Refusal, "before its offer"):
            admitted_sides(self.src, 4, {"S"})

    def test_side_grace_boundary(self):
        for level, expected in ((6, ("E",)), (7, ("E",)), (8, ("E", "S")),
                                (13, ("E", "S")), (14, ("E", "S", "N")),
                                (22, ("E", "S", "N")), (23, ("E", "S", "N", "W"))):
            with self.subTest(level=level):
                self.assertEqual(admitted_sides(self.src, level, set()), expected)
        self.assertEqual(admitted_sides(self.src, 22, {"W"}), ("E", "S", "N", "W"))

    def test_invalid_paid_side(self):
        with self.assertRaises(Refusal):
            admitted_sides(self.src, 6, {"X"})

    def test_asset_runtime_stays_held(self):
        self.assertTrue(all("runtime_asset_and_admission_not_verified" in e.holds for e in self.src.roster.values()))

    def test_unset_selectors_refuse(self):
        for level, reason in ((10, "l10_post_mr_normal_held"), (27, "swap_rng_policy_held"),
                              (11, "insufficient_sides_normalization_unset")):
            with self.subTest(level=level):
                self.assertIn(reason, authored_preview(self.src, level)["holds"])
                with self.assertRaisesRegex(Refusal, "no fallback"):
                    ticket_fixture(self.src, **dict(TICKET, level=level))
        with self.assertRaisesRegex(Refusal, "no authored milestone"):
            authored_preview(self.src, 9, milestone=True)

    def test_selector_scope(self):
        with self.assertRaises(Refusal):
            authored_preview(self.src, 10, milestone="off")
        with self.assertRaises(Refusal):
            ticket_fixture(self.src, **dict(TICKET, raid_id="player-real-id"))

    def test_power_exact(self):
        self.assertEqual(effective_power(STATS), D("2.5"))
        identity = {k: 0 for k in STATS}
        self.assertEqual(effective_power(identity), D(1))

    def test_wallet_tender_vip_inputs_rejected(self):
        for key in ("wallet", "gems", "tender", "purchase_history", "vip", "is_game_master"):
            with self.subTest(key=key), self.assertRaises(Refusal):
                effective_power(dict(STATS, **{key: 1}))

    def test_missing_power_input_rejected(self):
        with self.assertRaises(Refusal):
            effective_power({"effective_attack_bonus": "0"})

    def test_defense_outside_bounds_fails(self):
        for n in ("0.60001", "1", "-0.1"):
            with self.subTest(n=n), self.assertRaises(Refusal):
                effective_power(dict(STATS, effective_defense_reduction=n))

    def test_nonfinite_float_boolean_fail(self):
        for value in (D("NaN"), D("Infinity"), True, 0.2, "-1"):
            with self.subTest(v=str(value)), self.assertRaises(Refusal):
                effective_power(dict(STATS, effective_attack_bonus=value))

    def test_normal_threat_unclamped(self):
        small = threat_fixture(self.src, 9, STATS, "raid", "normal_fixture")
        big = threat_fixture(self.src, 9, dict(STATS, effective_attack_bonus="100"), "raid", "normal_fixture")
        self.assertGreater(big["threat"], small["threat"])
        self.assertEqual(small["hp_lab"], D("1.35"))
        self.assertEqual(small["damage_lab"], D("1.282"))
        self.assertEqual(small["level_fit_lab"], D("1.649"))

    def test_field_and_raid_exponents_differ(self):
        raid = threat_fixture(self.src, 1, STATS, "raid", "normal_fixture")
        field = threat_fixture(self.src, 1, STATS, "field", "normal_fixture")
        self.assertGreater(raid["threat"], field["threat"])
        self.assertGreater(field["threat"], 1)

    def test_threat_sweep_has_no_artificial_steps_or_phase_leak(self):
        attack_hp = tuple(map(D, ("0", ".000000000001", ".05", ".20", "1", "10")))
        defenses = tuple(map(D, ("0", ".000000000001", ".1", ".25", ".4", ".599999999999", ".6")))
        prior = {}
        with localcontext() as ctx:
            ctx.prec = 72
            for status in product(attack_hp, attack_hp, defenses):
                a, h, d = status
                stats = dict(zip(STATS, status, strict=True))
                power = (1 + a) * (1 + h) / (1 - d)
                values = {}
                for phase in ("field", "raid"):
                    result = threat_fixture(self.src, 21, stats, phase, "normal_fixture")
                    with self.subTest(status=status, phase=phase):
                        self.assertEqual(result["status"], "fixture_only")
                        self.assertEqual(result["emergency_extra"], 0)
                        # Check integer-power identities, independent of the
                        # implementation's fractional exponent operation.
                        actual = result["threat"] ** (5 if phase == "field" else 2)
                        expected = power ** (2 if phase == "field" else 1)
                        self.assertLess(abs(actual / expected - 1), D("1e-34"))
                    values[phase] = result["threat"]
                for axis, choices in enumerate((attack_hp, attack_hp, defenses)):
                    index = choices.index(status[axis])
                    if index:
                        predecessor = list(status)
                        predecessor[axis] = choices[index - 1]
                        for phase in values:
                            self.assertGreater(values[phase], prior[tuple(predecessor)][phase])
                self.assertGreaterEqual(values["raid"], values["field"])
                prior[status] = values
        self.assertEqual(len(prior), 252)
        print("Threat fixture sweep: 252 stat profiles, 504 phase checks")

    def test_gm_multiplier_and_capability_scope(self):
        gm = threat_fixture(self.src, 2, {k: 0 for k in STATS}, "raid", "sanitized_gm_fixture")
        self.assertEqual((gm["threat"], gm["hp_lab"], gm["damage_lab"], gm["emergency_extra"]),
                         (D("1.35"), D("0.9669"), D("1.10860"), 1))
        for capability in ("GM_CHALLENGE", True, None):
            with self.subTest(capability=capability), self.assertRaises(Refusal):
                threat_fixture(self.src, 2, STATS, "raid", capability)

    def test_resource_and_gem_history_yield_identical_bytes(self):
        stories = (("earned resources", STATS), ("optional Gems", dict(reversed(tuple(STATS.items())))))
        out = [ticket_fixture(self.src, **dict(TICKET, stats=stats)) for _, stats in stories]
        self.assertEqual(out[0], out[1])
        self.assertNotIn(b"tender", out[0])

    def test_reload_uses_exact_witness(self):
        raw = ticket_fixture(self.src, **TICKET)
        digest = witness_digest(raw)
        with tempfile.TemporaryDirectory() as d:
            p = Path(d) / "fixture.json"
            p.write_bytes(raw)
            self.assertEqual(resume_fixture(p.read_bytes(), digest), raw)
        for other in (b"", raw + b" ", ticket_fixture(self.src, **dict(TICKET, seed=42))):
            with self.subTest(changed=hashlib.sha256(other).hexdigest()), self.assertRaises(Refusal):
                resume_fixture(other, digest)

    def test_timing_and_no_admission(self):
        raw = json.loads(ticket_fixture(self.src, **TICKET))
        self.assertEqual((raw["warn_at"], raw["reveal_at"]), (100, 340))
        self.assertEqual(raw["timing_basis"], "fixture_relative_active_seconds")
        self.assertFalse(raw["enabled"])
        self.assertEqual(raw["roster"], {"alpha": 1, "wolf": 2})
        with self.assertRaises(Refusal):
            ticket_fixture(self.src, **dict(TICKET, active_tick=299))

    def test_200_deterministic_fixture_seeds_per_supported_intro(self):
        for level in range(1, 6):
            with self.subTest(level=level):
                payloads = []
                for seed in range(20261205, 20261405):
                    args = dict(TICKET, seed=seed, level=level)
                    first = ticket_fixture(self.src, **args)
                    self.assertEqual(first, ticket_fixture(self.src, **args))
                    payloads.append(witness_digest(first))
                self.assertEqual(len(set(payloads)), 200)


def normal_case(level):
    def test(self):
        result = authored_preview(self.src, level)
        slots = 3 if level <= 10 else 6 if level <= 27 else 8 if level <= 30 else 10
        count = dict(result["counts"])
        self.assertEqual(sum(count.values()), slots)
        self.assertEqual(count["alpha"], 1 if level <= 20 else 2 if level <= 40 else 3)
        self.assertNotIn("pilferer", count)
        self.assertFalse(result["enabled"])
    return test


def milestone_case(mr, level):
    def test(self):
        result = authored_preview(self.src, level, milestone=True)
        self.assertEqual((result["milestone"], dict(result["counts"])), (mr, MILESTONES[mr]))
        self.assertGreater(self.src.milestone_fit[mr], 0)
        self.assertFalse(result["enabled"])
    return test


def gate_case(eid, starts):
    def test(self):
        enemy = self.src.roster[eid]
        for phase, cutoff in zip(("field", "raid"), starts, strict=True):
            if cutoff is None:
                self.assertFalse(enemy.eligible(phase, 50))
            else:
                self.assertTrue(enemy.eligible(phase, cutoff))
                if cutoff > 1:
                    self.assertFalse(enemy.eligible(phase, cutoff - 1))
    return test


for level in range(1, 51):
    setattr(LabTests, f"test_normal_level_{level:02d}", normal_case(level))
for mr, level in EXPECTED_MILESTONES.items():
    setattr(LabTests, f"test_milestone_{mr}", milestone_case(mr, level))
for eid, starts in GATES.items():
    setattr(LabTests, f"test_roster_gate_{eid}", gate_case(eid, starts))


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--pack", required=True, type=Path)
    args = parser.parse_args()
    PACK = args.pack
    unittest.main(argv=[sys.argv[0]])
