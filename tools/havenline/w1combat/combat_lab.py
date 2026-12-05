"""World 1 Lane B source/Director lab. Not imported by the game or a server."""
from __future__ import annotations

import csv
import hashlib
import io
import json
import re
from dataclasses import dataclass
from decimal import Decimal, InvalidOperation, localcontext
from pathlib import Path
from types import MappingProxyType
from typing import Mapping

PINS = MappingProxyType({
    "manifest.json": "4d01c8a7b7fdfb91803b7d3010ca46dd67e2e5502ded09d9e268d593abb2688f",
    "enemies.json": "0a4682b27fb57b9a1f320639d4e5da75d7cdaa8e3178f29d131f9004f2fc409a",
    "raid_bands.json": "d2c974e59b184d3862780e238a6fad3ca6c2100c2336b3f46953874445acd793",
    "director_rules.json": "db089907255e27d0c54e3115970dd4c0836dbe9ebc682773dc01f068eabdaf92",
    "director_ramp_l01_l50.csv": "d484c65f8da199e85c3191f3a1fce4ceacaf43ca026cab79e582d365464eb9e6",
    "spawn_tables_l01_l50.csv": "5af3e2e80632a9bdde64eea0bd0f78c79de4e12e2c6c8c9dde69b1573c3c50a0",
})
SOURCE_FIELDS = frozenset(
    "enemy_id name rig_family field_intro raid_intro role base_hp base_damage "
    "wind_up_frames_30fps width_class counters authority".split()
)
EXTRAS = {
    "pilferer": frozenset({"spawn_schedule"}),
    "ice_brute": frozenset({"reskin_of", "tp_proxy_proposal", "tp_numeric"}),
    **{name: frozenset({"tp_proxy_proposal", "tp_numeric"})
       for name in ("tusk_boar", "powder_sapper")},
    **{f"boss_{tier}": frozenset({"site_damage_range"}) for tier in range(1, 5)},
}
RIGS = frozenset({"quadruped", "humanoid", "bear", "deer", "yeti", "humanoid_large"})
SIDES = ("E", "S", "N", "W")
STAT_KEYS = frozenset(("effective_attack_bonus", "effective_hp_bonus", "effective_defense_reduction"))
SCHEMA = "havenline.world1.lane_b.lab.v1"
LAB_ID = "w1_combat_seam_fixture"
EXPECTED_MILESTONES = {f"MR{i}": i for i in range(10, 51, 10)}
SPAWN_HEADER = (
    "level", "normal_slots", "normal_alphas", "normal_mix_counts_json", "normal_mix_status",
    "swaps_json", "milestone", "milestone_counts_json", "field_intros", "danger_codes",
    "side_candidates", "p_two_side", "p_three_side",
)
RAMP_HEADER = (
    "level", "hp_mult_lab", "dmg_mult_lab", "level_fit_mult", "median_raid_fail_pct",
    "lowskill_raid_fail_pct", "gm_challenge_raid_fail_pct", "oracle_raid_fail_pct",
    "median_G2_pct", "median_resources_only_pct",
)


class Refusal(ValueError):
    """Invalid fixture or an explicitly unsupported/held path."""


def require(ok: bool, reason: str) -> None:
    if not ok:
        raise Refusal(reason)


def pairs(items):
    result = {}
    for key, value in items:
        require(key not in result, "duplicate JSON key")
        result[key] = value
    return result


def parse_json(data):
    def nonfinite(_):
        raise Refusal("nonfinite JSON constant")
    return json.loads(data, object_pairs_hook=pairs, parse_float=Decimal, parse_constant=nonfinite)


def integer(value, low=1, high=None):
    require(type(value) is int and low <= value and (high is None or value <= high), "invalid integer")
    return value


def integer_text(value):
    require(type(value) is str and re.fullmatch(r"0|[1-9][0-9]*", value) is not None, "invalid integer text")
    return int(value)


def fraction(value):
    require(type(value) in (str, int, Decimal), "expected exact decimal fraction")
    if isinstance(value, str):
        require(re.fullmatch(r"[+-]?(?:0|[1-9][0-9]*)(?:\.[0-9]+)?", value) is not None,
                "expected canonical decimal text")
    try:
        result = Decimal(value)
    except InvalidOperation as exc:
        raise Refusal("invalid decimal") from exc
    require(result.is_finite() and abs(result) <= Decimal("1e6") and result.as_tuple().exponent >= -12,
            "nonfinite or out-of-range lab input")
    return result


def fields(value, wanted):
    require(isinstance(value, Mapping) and set(value) == wanted, "missing or unknown record fields")


@dataclass(frozen=True)
class Enemy:
    id: str
    field_intro: int | None
    raid_intro: int | None
    rig: str
    hp: int | None
    damage: int | None
    windups: tuple[tuple[str, int], ...]
    width_class: str
    role: str
    counters: tuple[str, ...]
    authority: str

    def eligible(self, phase, level):
        integer(level, 1, 50)
        require(phase in ("field", "raid"), "unknown phase")
        start = self.field_intro if phase == "field" else self.raid_intro
        return start is not None and level >= start

    @property
    def holds(self):
        return tuple(reason for absent, reason in (
            (self.hp is None, "authored_hp_missing"),
            (self.damage is None, "authored_damage_missing"),
            (not self.windups, "authored_windups_missing"),
            (True, "runtime_asset_and_admission_not_verified"),
        ) if absent)


def parse_enemy(row):
    require(isinstance(row, dict) and isinstance(row.get("enemy_id"), str), "missing enemy ID")
    enemy_id = row["enemy_id"]
    require(re.fullmatch(r"[a-z][a-z0-9_]*", enemy_id) is not None, "invalid enemy ID")
    fields(row, SOURCE_FIELDS | EXTRAS.get(enemy_id, frozenset()))
    require(isinstance(row["rig_family"], str) and row["rig_family"] in RIGS, "unknown rig family")
    for key in ("name", "role", "width_class", "authority"):
        require(isinstance(row[key], str) and bool(row[key].strip()), f"missing {key}")
    counters = [] if row["counters"] == "UNSET" else row["counters"]
    require(isinstance(counters, list)
            and all(isinstance(c, str) and c.strip() for c in counters), "bad counters")
    winds = row["wind_up_frames_30fps"]
    if winds == "UNSET":
        winds = {}
    require(isinstance(winds, dict), "bad wind-ups")
    for clip, frames in winds.items():
        require(re.fullmatch(r"[a-z][a-z0-9_]*", clip) is not None, "bad clip identifier")
        integer(frames, 18 if clip == "heavy" else 8, 300)
    for flag in ("field_intro", "raid_intro"):
        if row[flag] is not None:
            integer(row[flag], 1, 50)
    return Enemy(enemy_id, row["field_intro"], row["raid_intro"], row["rig_family"],
                 None if row["base_hp"] == "UNSET" else integer(row["base_hp"]),
                 None if row["base_damage"] == "UNSET" else integer(row["base_damage"]),
                 tuple(sorted(winds.items())), row["width_class"], row["role"],
                 tuple(counters), row["authority"])


def mix_counts(raw, roster, level):
    counts = parse_json(raw)
    require(isinstance(counts, dict), "mix is not a count record")
    for name, count in counts.items():
        require(name in roster and roster[name].eligible("raid", level), "ineligible raid roster member")
        integer(count, 1, 100)
    return tuple(sorted(counts.items()))


@dataclass(frozen=True)
class SpawnRow:
    level: int
    normal: tuple[tuple[str, int], ...]
    normal_status: str
    milestone: str
    milestone_mix: tuple[tuple[str, int], ...]
    field_intros: tuple[str, ...]
    side_candidates: tuple[str, ...]
    p2: Decimal
    p3: Decimal
    swap_count: int


def parse_spawn(r, roster):
    fields(r, frozenset(SPAWN_HEADER))
    level = integer(integer_text(r["level"]), 1, 50)
    normal = mix_counts(r["normal_mix_counts_json"], roster, level)
    require(sum(c for _, c in normal) == integer_text(r["normal_slots"])
            and dict(normal).get("alpha", 0) == integer_text(r["normal_alphas"]), "normal slot census mismatch")
    require(r["normal_mix_status"] == ("ASSUMPTION_NONSHIPPING" if level == 10 else "source_design"),
            "bad normal mix authority")
    mr = r["milestone"]
    require(mr == (f"MR{level}" if level % 10 == 0 else ""), "bad milestone placement")
    milestone = mix_counts(r["milestone_counts_json"], roster, level)
    require(bool(mr) == bool(milestone), "missing or unexpected milestone mix")
    require("pilferer" not in dict(normal) and "pilferer" not in dict(milestone), "C17 pilferer has no raid slot")
    swaps = parse_json(r["swaps_json"])
    require(isinstance(swaps, list), "swaps must be a list")
    identifiers = set()
    for swap in swaps:
        fields(swap, {"from_id", "to_id", "min_level", "max_replacements", "p"})
        source, dest = swap["from_id"], swap["to_id"]
        require(isinstance(source, str) and isinstance(dest, str) and source != dest
                and (source, dest) not in identifiers, "bad or duplicate swap")
        identifiers.add((source, dest))
        require(source in dict(normal) and dest in roster and dest != "pilferer"
                and roster[dest].eligible("raid", level), "ineligible swap")
        integer(swap["min_level"], 1, level)
        integer(swap["max_replacements"], 1, dict(normal)[source])
        require(0 < fraction(swap["p"]) <= 1, "bad swap probability")
    intros = tuple(filter(None, r["field_intros"].split(";")))
    require(len(intros) == len(set(intros))
            and set(intros) == {eid for eid, enemy in roster.items() if enemy.field_intro == level},
            "field intro census mismatch")
    sides = tuple(r["side_candidates"].split(";"))
    require(bool(sides) and sides == SIDES[:len(sides)], "bad side order or unknown side")
    p2, p3 = fraction(r["p_two_side"]), fraction(r["p_three_side"])
    require(0 <= p2 <= 1 and 0 <= p3 <= 1 and p2 + p3 <= 1, "bad side probabilities")
    return SpawnRow(level, normal, r["normal_mix_status"], mr, milestone, intros, sides, p2, p3, len(swaps))


def csv_rows(contents, header, extras=()):
    rows = csv.DictReader(io.StringIO(contents.decode("utf-8"), newline=""))
    require(tuple(rows.fieldnames or ()) == header, "bad CSV columns")
    out = list(rows)
    require(len(out) == 50 + len(extras) and all(None not in r and None not in r.values() for r in out),
            "CSV data does not encode 50 complete rows")
    require([r["level"] for r in out] == [str(i) for i in range(1, 51)] + list(extras),
            "invalid level row order")
    return out


@dataclass(frozen=True)
class Source:
    roster: Mapping[str, Enemy]
    spawn: tuple[SpawnRow, ...]
    ramp: tuple[tuple[Decimal, Decimal, Decimal], ...]
    milestone_fit: Mapping[str, Decimal]
    offers: Mapping[str, int]
    grace: int


def load_source(pack):
    pack = Path(pack).resolve(strict=True)
    content = {}
    for name, expected in PINS.items():
        path = pack / name
        require(path.is_file() and not path.is_symlink(), "missing or unsafe pinned input")
        raw = path.read_bytes()
        require(hashlib.sha256(raw).hexdigest() == expected, f"modified input: {name}")
        content[name] = raw
    doc = parse_json(content["enemies.json"])
    fields(doc, {"schema", "status", "width_gates_m", "width_authority", "enemies"})
    require(doc["schema"] == "havenline.world1.enemies.v1" and doc["status"] == "source_design_not_runtime",
            "invalid roster provenance")
    require(doc["width_gates_m"] == {"lane": Decimal("1.4"), "door": Decimal("2.12"), "belt_gap": Decimal("1.026")},
            "dimensions changed")
    roster = {}
    for row in doc["enemies"]:
        enemy = parse_enemy(row)
        require(enemy.id not in roster, "duplicate enemy ID")
        roster[enemy.id] = enemy
    require(len(roster) == 19, "roster total mismatch")
    spawn = tuple(parse_spawn(r, roster) for r in csv_rows(content["spawn_tables_l01_l50.csv"], SPAWN_HEADER))
    bands = parse_json(content["raid_bands.json"])
    require(bands["schema"] == "havenline.world1.raid_bands.v1"
            and bands["entrance"] == "server_seeded"
            and bands["warning_generic_s"] == 300 and bands["warning_reveal_s"] == 60,
            "raid policy mismatch")
    milestones = {r["id"]: r for r in bands["milestones"]}
    require(set(milestones) == set(EXPECTED_MILESTONES), "missing or unknown threshold")
    for row in spawn:
        def matching(band_name):
            m = [r for r in bands[band_name] if r["min_level"] <= row.level <= r["max_level"]]
            require(len(m) == 1, "missing or overlapping raid bands")
            return m[0]
        side_band = matching("sides_open")
        probs = matching("side_probabilities")
        normal_band = matching("bands")
        require(tuple(side_band["sides"]) == row.side_candidates
                and (probs["p_two_side"], probs["p_three_side"]) == (row.p2, row.p3)
                and normal_band["mix"] == dict(row.normal), "raid source cross-check mismatch")
        if row.milestone:
            m = milestones[row.milestone]
            require(row.level == m["threshold"] == EXPECTED_MILESTONES[row.milestone]
                    and m["mix"] == dict(row.milestone_mix) and m["slots"] == sum(dict(row.milestone_mix).values())
                    and m["alphas"] == dict(row.milestone_mix).get("alpha", 0), "milestone census mismatch")
    director = parse_json(content["director_rules.json"])
    require(director["wallet_blind"] is True and frozenset(director["power_inputs"]) == STAT_KEYS
            and director["normal_threat_cap"] is None and director["ramp_source_sha256"] == PINS["director_ramp_l01_l50.csv"]
            and (director["alpha_raid"], director["field_exponent"]) == (Decimal(".5"), Decimal(".4"))
            and director["gm_challenge"] == {"threat_multiplier": Decimal("1.35"), "hp_multiplier": Decimal("1.1"),
                                             "damage_multiplier": Decimal("1.15"), "emergency_extra": 1},
            "Director policy mismatch")
    ramp_csv = csv_rows(content["director_ramp_l01_l50.csv"], RAMP_HEADER, EXPECTED_MILESTONES)
    ramp = tuple(tuple(fraction(r[k]) for k in RAMP_HEADER[1:4]) for r in ramp_csv[:50])
    milestone_fit = {}
    for row in ramp_csv[50:]:
        require(row["hp_mult_lab"] == row["dmg_mult_lab"] == "", "milestone stat remap not authorized")
        fit = fraction(row["level_fit_mult"])
        require(fit > 0, "invalid milestone lab fit")
        milestone_fit[row["level"]] = fit
    require(all(min(row) > 0 for row in ramp), "invalid lab ramp")
    allow = bands["side_admission"]
    require(allow["insufficient_open_sides_normalization"] == "UNSET" and allow["pools_are_maximum_candidates"] is True
            and allow["cannot_enter_before_published_side_band"] is True and allow["level_offered"] == {"S": 5, "N": 11, "W": 20}
            and allow["require_outpost_or_grace_levels"] == 3, "invalid side guarantee")
    return Source(MappingProxyType(roster), spawn, ramp, MappingProxyType(milestone_fit), MappingProxyType(allow["level_offered"]),
                  allow["require_outpost_or_grace_levels"])


def admitted_sides(source, level, paid_sides):
    integer(level, 1, 50)
    require(type(paid_sides) in (set, frozenset) and paid_sides <= set(source.offers), "invalid paid-side snapshot")
    require(all(source.offers[s] <= level for s in paid_sides), "paid outpost before its offer")
    return tuple(s for s in source.spawn[level - 1].side_candidates
                 if s == "E" or s in paid_sides or level >= source.offers[s] + source.grace)


def effective_power(stats):
    fields(stats, STAT_KEYS)
    a, h, d = (fraction(stats[k]) for k in ("effective_attack_bonus", "effective_hp_bonus",
                                          "effective_defense_reduction"))
    require(a >= 0 and h >= 0 and 0 <= d <= Decimal(".6"), "invalid effective stats; no clamping")
    with localcontext() as ctx:
        ctx.prec = 38
        return (1 + a) * (1 + h) / (1 - d)


def threat_fixture(source, level, stats, phase, fixture_capability):
    integer(level, 1, 50)
    require(phase in ("raid", "field"), "unknown phase")
    require(fixture_capability in ("normal_fixture", "sanitized_gm_fixture"), "unsupported fixture capability")
    with localcontext() as ctx:
        ctx.prec = 38
        gm = fixture_capability == "sanitized_gm_fixture"
        p = effective_power(stats)
        threat = p ** (Decimal(".5") if phase == "raid" else Decimal(".4"))
        # A review witness only. Expose lab coefficients separately; no live stat rounding or second application.
        hp, dmg, level_fit = source.ramp[level - 1]
        return {
            "schema": SCHEMA, "system_id": LAB_ID, "status": "fixture_only",
            "power": p, "threat": threat * (Decimal("1.35") if gm else 1),
            "hp_lab": hp * (Decimal("1.10") if gm else 1),
            "damage_lab": dmg * (Decimal("1.15") if gm else 1),
            "level_fit_lab": level_fit, "emergency_extra": 1 if gm else 0,
        }


def authored_preview(source, level, *, milestone=False):
    """List authored slots without spawning, selecting swaps, or admitting a raid."""
    integer(level, 1, 50)
    require(type(milestone) is bool, "invalid fixture selector")
    row = source.spawn[level - 1]
    require(not milestone or bool(row.milestone), "no authored milestone at this threshold")
    counts = row.milestone_mix if milestone else row.normal
    holds = set()
    if row.normal_status != "source_design" and not milestone:
        holds.add("l10_post_mr_normal_held")
    if row.swap_count and not milestone:
        holds.add("swap_rng_policy_held")
    if row.p2 or row.p3:
        holds.add("insufficient_sides_normalization_unset")
    for enemy_id, _ in counts:
        holds.update(f"{enemy_id}:{reason}" for reason in source.roster[enemy_id].holds)
    return {"schema": SCHEMA, "system_id": LAB_ID, "phase": "fixture_only", "enabled": False,
            "counts": counts, "holds": tuple(sorted(holds)), "milestone": row.milestone if milestone else ""}


def ticket_fixture(source, *, level, stats, fixture_capability, raid_id, seed, active_tick, paid_sides):
    """Deterministic single-side witness only; never an authoritative ticket."""
    require(isinstance(raid_id, str) and re.fullmatch(r"fixture_[a-z0-9_]{1,48}", raid_id) is not None,
            "only fixture raid IDs are permitted")
    integer(seed, 0, 2**64 - 1)
    integer(active_tick, 300, 2**53 - 1)
    threat = threat_fixture(source, level, stats, "raid", fixture_capability)
    row = source.spawn[level - 1]
    sides = admitted_sides(source, level, paid_sides)
    require(len(sides) == 1 and not (row.p2 or row.p3 or row.swap_count or row.milestone)
            and row.normal_status == "source_design", "single-side witness unavailable; no fallback")
    payload = {
        "schema": SCHEMA, "system_id": LAB_ID, "status": "fixture_only", "enabled": False,
        "source": PINS["manifest.json"], "raid_id": raid_id, "seed": seed, "level": level, "sides": list(sides),
        "entrances": {sides[0]: f"fixture_entrance_{sides[0].lower()}"},
        "roster": dict(row.normal), "boss_side": None, "timing_basis": "fixture_relative_active_seconds",
        "active_tick": active_tick, "warn_at": active_tick - 300, "reveal_at": active_tick - 60,
        "fixture_capability": fixture_capability,
        "power": canonical_decimal(threat["power"]), "threat": canonical_decimal(threat["threat"]),
    }
    return json.dumps(payload, ensure_ascii=True, sort_keys=True, separators=(",", ":")).encode("ascii")


def canonical_decimal(value):
    text = format(value, "f")
    return text.rstrip("0").rstrip(".") if "." in text else text


def witness_digest(raw):
    require(type(raw) is bytes and len(raw) <= 4096, "invalid witness payload")
    return hashlib.sha256(raw).hexdigest()


def resume_fixture(raw, expected):
    """Preserve immutable bytes validated against an external fixture identity."""
    require(isinstance(expected, str) and re.fullmatch(r"[0-9a-f]{64}", expected) is not None
            and witness_digest(raw) == expected, "missing or changed fixture witness; do not reroll")
    payload = parse_json(raw)
    require(isinstance(payload, dict) and payload.get("schema") == SCHEMA
            and payload.get("system_id") == LAB_ID and payload.get("source") == PINS["manifest.json"]
            and payload.get("status") == "fixture_only" and payload.get("enabled") is False,
            "wrong fixture witness")
    return raw
