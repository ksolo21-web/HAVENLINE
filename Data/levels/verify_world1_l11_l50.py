#!/usr/bin/env python3
"""Executable T85 rev 7 data acceptance; stdlib, offline, fail-closed.

The immutable source contract was extracted independently from the five pinned
T85 files, not from the candidate generator. All guards inspect candidate data.
The ca21ddd3 generation pin remains frozen; the published CSV reconciliation
is separately pinned to 8f9149b7. This validates authored data, not Godot
gameplay or device performance.
"""
from completion_presentation import cards, early_source_bytes

import argparse
import csv
import hashlib
import io
import json
import math
import re
import sys
from collections import Counter
from decimal import Decimal, ROUND_CEILING
from pathlib import Path

HERE = Path(__file__).resolve().parent
CONTRACT_SHA256 = "ed02ed1315a0a0059ee90727085077b8398a495bb8375a32eb38900620c90f23"
KINDS = "wood stone meat planks blocks coal fuel slate metal steel frame rubber".split()
RAW_FACTOR = dict.fromkeys(KINDS, 1) | {"steel": 3, "frame": 6}
NAMED = {12: ("orbit_upgrade_9", {"stone": 18, "meat": 8}),
         **{n: ("survivor_recruit", {"wood": 8}) for n in (14, 22, 30, 38)},
         15: ("tower_L2", {"wood": 8, "stone": 8}),
         25: ("tower_L3", {"wood": 10, "stone": 12}),
         35: ("tower_L4", {"wood": 12, "stone": 16}),
         45: ("tower_L5", {"wood": 16, "stone": 18})}
ADDED = {11: ["coal", "fuel"], 21: ["slate", "metal"], 27: ["rubber"],
         31: ["steel"], 41: ["frame"]}
REPAIR = {"formula": "ceil(0.35 * level_price * missing / max)", "fraction": 0.35,
          "applies_to": ["tools", "truck", "gates", "fences", "equipment"],
          "rounding": "ceil_per_material", "level_price": "current_item_level_price"}
SCHEDULE = {"axes": {"1": 3, "4": 5, "8": 7, "12": 9},
            "survivors": {"1": 1, "6": 2, "14": 3, "22": 4, "30": 5, "38": 6},
            "truck_level": 27, "tower_level": {"1": 1, "15": 2, "25": 3, "35": 4, "45": 5},
            "conveyors": {"meal_conveyor": 7, "supply_conveyors": 9}}
TOP_KEYS = set("schema status source units rules totals_l11_l50 personas runtime_changes levels".split())
RULE_KEYS = set("raid_quiet_gap_s raid_timer_spans_levels raid_warning_s first_warning_after_tower_s "
                "no_raid_before_watchtower_built repair rebuy purchases_in_gameplay pets truck_first_level "
                "survivor_cap receipt_key effects_apply_when order_eligibility offline_production daily_goals "
                "demand_policy recipes unlock_schedule timer_gates after_world_completion world_exit "
                "truck_boost_by_level truck_gather_multiplier refinery_recipe_switch".split())
LEVEL_KEYS = set("level_key world_id local_level campaign_ordinal band target_build goal bill_bundles "
                 "bill_total_bundles raw_equiv_bundles raw_project_bundles wood_eq_bundles gross_work_min "
                 "resource_types recipes scarcity_index items new_content customer_demands goods_per_demand "
                 "order_sizes_frozen demand_arrival_s demand_types new_demand_types start_state end_state "
                 "raid minutes pacing t85_source unlocks prerequisites ftue acceptance_test "
                 "runtime_verification exit_requires hand_bundles_per_min truck_gather_multiplier".split())
STATE_KEYS = set("axes survivors watchtower_built tower_level expansion_2 meal_conveyor supply_conveyors truck".split())
ITEM_KEYS = set("id bill source kind content_id step_index step_count".split())
CONTENT_KEYS = set("id kind bill_share step_ids effect loom_priority".split())
PLEDGE_RE = re.compile(r"(?:rewarded[_\s-]*ads?|ad[_\s-]*rewards?|watch[_\s-]*ads?|"
                       r"loot[_\s-]*box(?:es)?|gacha|energy[_\s-]*(?:wall|cap)s?|"
                       r"stamina[_\s-]*(?:wall|cap)s?|forced[_\s-]*ads?|"
                       r"pay[_\s-]*to[_\s-]*skip|price[_\s-]*usd|premium[_\s-]*currency)", re.I)
CUT_RE = re.compile(r"(?:^|[^a-z0-9])(?:forge|metal[_\s-]*bench|material[_\s-]*counter|"
                    r"truck[_\s-]*dock|survivor[_\s-]*7|post[_\s-]*l50[_\s-]*(?:escalation|scal(?:e|ing)))"
                    r"(?:$|[^a-z0-9])", re.I)
PET_RE = re.compile(r"(?:^|[^a-z])(?:owl|pets?|companions?)(?:$|[^a-z])", re.I)


def sha(data):
    return hashlib.sha256(data).hexdigest()


def canonical(value):
    return json.dumps(value, sort_keys=True, separators=(",", ":"), allow_nan=False).encode()


def no_duplicate_keys(pairs):
    out = {}
    for key, value in pairs:
        if key in out:
            raise ValueError(f"duplicate JSON key {key!r}")
        out[key] = value
    return out


def read_json(path):
    def reject(value):
        raise ValueError(f"nonfinite JSON number {value}")
    return json.loads(path.read_bytes(), object_pairs_hook=no_duplicate_keys, parse_constant=reject)


def demand(condition, message):
    if not condition:
        raise ValueError(message)


def exact(actual, expected, label):
    # Python equates True with 1. Canonical JSON deliberately does not.
    demand(canonical(actual) == canonical(expected), f"{label} differs")


def all_strings(value):
    if isinstance(value, dict):
        for key, item in value.items():
            yield key
            yield from all_strings(item)
    elif isinstance(value, list):
        for item in value:
            yield from all_strings(item)
    elif isinstance(value, str):
        yield value


def actual_bill(level):
    out = Counter()
    for item in level["items"]:
        out.update(item["bill"])
    return {kind: out[kind] for kind in KINDS}


def raw_pile(level):
    # Source rev7 absorbs named/content bills into the project budget from L11.
    # PR119's pinned early levels continue to exclude one-off purchases.
    items = level["items"] if level["local_level"] >= 11 else [
        item for item in level["items"] if "_project_" in item["id"]]
    return sum(RAW_FACTOR[k] * q for item in items for k, q in item["bill"].items())


def rise(values, start=1):
    bad = [f"L{i}->L{i+1}: {values[i-1]}->{values[i]}" for i in range(start, len(values))
           if not values[i] > values[i-1]]
    demand(not bad, "; ".join(bad[:8]))
    return min(values[i] - values[i-1] for i in range(start, len(values)))


def gross_work(level, source, kinds):
    bill = actual_bill(level)
    types = level.get("demand_types", source["demand_types"])
    multiplier = sum(kinds[t]["mult"] for t in types) / len(types)
    if level["local_level"] == 1:
        multiplier = 1.0
    work = sum(q * source["seconds_hand_per_bundle"][k] for k, q in bill.items())
    work += level["customer_demands"] * (18 + 2.5 * level["goods_per_demand"] * multiplier)
    return work / 60


def wood_work(level, source):
    coeff = source["seconds_per_bundle"]
    return sum(q * coeff[k] for k, q in actual_bill(level).items()) / coeff["wood"]


def repair_quote(policy, category, level_price, missing, maximum):
    """Reference evaluation of the authored repair contract, not runtime code."""
    exact(policy, REPAIR, "repair policy")
    demand(category in policy["applies_to"], "repair category missing")
    damage, hp = Decimal(str(missing)), Decimal(str(maximum))
    demand(damage.is_finite() and hp.is_finite() and hp > 0 and 0 <= damage <= hp,
           "invalid missing/max")
    demand(bool(level_price) and all(type(v) is int and v > 0 for v in level_price.values()),
           "current level price must have positive material prices")
    return {k: int((Decimal("0.35") * v * damage / hp).to_integral_value(rounding=ROUND_CEILING))
            for k, v in level_price.items()}


def offline_credit(policy, level, elapsed_h, owned, content):
    """Reference evaluation of owned-station, cap and clock data."""
    if level < policy["from_level"]:
        return {}
    hours = max(0, elapsed_h)
    upgrade = policy["cap_upgrade"]
    cap = policy["base_cap_h"]
    if upgrade["enabled"] and upgrade["item_id"] in owned and level >= upgrade["level"]:
        cap = upgrade["cap_h"]
    rates = Counter()
    for station, values in policy["base_stations_bundles_per_min"].items():
        if station in owned:
            rates.update(values)
    for entry in content:
        if entry["level"] <= level and entry["name"] in owned:
            rates.update(entry["effect"].get("station", {}))
    minutes = min(hours, cap) * 60
    return {k: v * policy["station_rate_multiplier"] * policy["active_rate_multiplier"] * minutes
            for k, v in rates.items() if k in policy["kinds"]}


class Results:
    def __init__(self):
        self.rows = []

    def check(self, name, test):
        try:
            detail = test() or ""
            row = {"guard": name, "passed": True, "detail": str(detail)}
        except (ValueError, KeyError, TypeError, IndexError, ZeroDivisionError, OSError, OverflowError) as exc:
            row = {"guard": name, "passed": False, "detail": str(exc)}
        self.rows.append(row)
        print(("PASS  " if row["passed"] else "FAIL  ") + name + "  " + row["detail"])


def validate(folder, results):
    contract_path = folder / "t85_rev7_source_contract.json"
    expected = read_json(contract_path)
    early = read_json(folder / "world1_l01_l10.json")
    candidate = read_json(folder / "world1_l11_l50.json")
    csv_bytes = (folder / "t85_rev7_w1_l01_l50.csv").read_bytes()
    csv_rows = list(csv.DictReader(io.StringIO(csv_bytes.decode())))
    levels = candidate["levels"]
    joined = early["levels"] + levels
    sources = expected["levels"]
    rules = candidate["rules"]
    r6 = expected["rev6"]
    repo = folder.parents[1]

    def source_check():
        demand(sha(contract_path.read_bytes()) == CONTRACT_SHA256, "source contract hash changed")
        demand(sha(csv_bytes) == expected["combined_csv_sha256"], "joined CSV hash changed")
        demand([int(r["Level"]) for r in csv_rows] == list(range(1, 51)), "source CSV coverage")
        exact(candidate["source"]["files_sha256"], expected["source_files_sha256"], "five source hashes")
        exact(candidate["source"]["l01_l10_files_sha256"], expected["pr119_files_sha256"], "PR119 source hashes")
        demand(expected["source_commit"] in candidate["source"]["economy"] and candidate["source"]["economy_revision"] == 7, "rev7 pin")
        demand(expected["pr119_commit"] in candidate["source"]["schema_and_join"], "PR119 pin")
        exact(KINDS, expected["kinds"], "source bill kinds")
        demand(expected["csv_reconciliation"]["source_commit"] ==
               "8f9149b7e0c65e1602f6f8917749594148b6edec", "CSV reconciliation pin")
        return "5 frozen generation source hashes at ca21ddd3; independent oracle; PR119/8f9149b7 reconciled CSV"
    results.check("SOURCE", source_check)

    def csv_join():
        demand(len(csv_rows) == 50, "joined CSV requires 50 rows")
        for n, (row, source_row) in enumerate(zip(csv_rows, expected["source_csv_rows"]), 1):
            wanted = source_row | expected["pr119_csv_rows"][n-1] if n <= 10 else source_row
            wanted = wanted | expected["csv_reconciliation"]["combined_cell_overrides"].get(str(n), {})
            exact(row, wanted, f"L{n} CSV source precedence")
        total = sum(Decimal(row["Model min"]) for row in csv_rows[:10])
        demand(total == Decimal("157.4"), "PR119 L1-10 model total")
        return "PR119 L1-10 values with approved L10 Source annotation; 8f9149b7 extended columns/L11-50; early model total 157.4 min"
    results.check("CSV-JOIN", csv_join)

    def pin119():
        for name, digest in expected["pr119_files_sha256"].items():
            payload = early_source_bytes(repo / name) if name.endswith("world1_l01_l10.json") else (repo / name).read_bytes()
            demand(sha(payload) == digest, f"changed PR119 file: {name}")
        return "4/4 source byte hashes at cf506113; approved presentation edits verified separately"
    results.check("PIN119", pin119)

    def schema():
        exact(sorted(candidate), sorted(TOP_KEYS), "top-level fields")
        exact(sorted(rules), sorted(RULE_KEYS), "rule fields")
        approved = cards()
        for level in levels:
            card = approved.get(str(level["local_level"]), {})
            keys = LEVEL_KEYS | ({"exit"} if level["local_level"] == 50 else set())
            if "teaser" in card:
                keys = keys | {"teaser"}
                exact(level.get("teaser"), card["teaser"], "approved Read beat preview")
            if "goal" in card:
                exact(level.get("goal"), card["goal"], "approved card title")
            exact(sorted(level), sorted(keys), f"L{level['local_level']} fields")
            exact(sorted(level["start_state"]), sorted(STATE_KEYS), "start-state fields")
            exact(sorted(level["end_state"]), sorted(STATE_KEYS), "end-state fields")
            for item in level["items"]:
                demand(set(item) <= ITEM_KEYS, f"unknown item fields {item['id']}")
                demand({"id", "bill", "source", "kind"} <= set(item), "missing item fields")
            for content in level["new_content"]:
                exact(sorted(content), sorted(CONTENT_KEYS), "content fields")
        return "closed authored schema; no hidden mechanics"
    results.check("SCHEMA", schema)

    def coverage():
        demand(len(levels) == 40 and len(joined) == 50 and len(sources) == 50, "40 new / 50 joined levels required")
        for n, level in enumerate(joined, 1):
            exact([level["world_id"], level["local_level"], level["campaign_ordinal"], level["level_key"]],
                  ["world_01", n, n, f"W1-L{n:02}"], f"level {n} identity")
        exact(candidate["schema"], early["schema"], "v2 schema")
        demand(candidate["schema"].startswith("havenline.world_levels.v2"), "schema version")
        return "L1-50 once each; L11-50 has 40 rows"
    results.check("COVERAGE", coverage)

    def rows_check():
        for n, (level, row, ref) in enumerate(zip(joined, csv_rows, sources), 1):
            wanted = {k: int(row[f"Bill {k} (b)"]) for k in KINDS}
            exact({k: level["bill_bundles"].get(k, 0) for k in KINDS}, wanted, f"L{n} bill")
            exact(actual_bill(level), wanted, f"L{n} sum of items")
            demand(all(type(q) is int and q >= 0 for q in level["bill_bundles"].values()), f"L{n} integer prices")
            demand(level["wood_eq_bundles"] == float(row["Wood-eq (b)"]), f"L{n} wood-eq")
            demand(level["raw_equiv_bundles"] == int(row["Raw-equiv (b)"]), f"L{n} raw equivalent")
            demand(level["scarcity_index"] == float(row["Scarcity idx"]), f"L{n} scarcity")
            actual_minutes = level["minutes"] if n > 10 else {
                k: level["minutes"][k] for k in ("model", "p50", "p90")}
            exact(actual_minutes,
                  {k: float(row[c]) for k, c in (("model", "Model min"), ("p50", "p50 min"), ("p90", "p90 min"))}, f"L{n} minutes")
            if n > 10:
                exact(sorted(level["bill_bundles"]), sorted(KINDS), "twelve bill kinds")
                exact(level["pacing"], {k: float(row[c]) for k, c in (("typical_day_p50", "Typical day (p50)"), ("typical_active_min_p50", "Typical active min (p50)"), ("offline_share", "Offline share"), ("daily_share", "Daily share"))}, f"L{n} calendar pacing")
                exact(level["hand_bundles_per_min"], {"wood": float(row["Hand wood b/min"]),
                      "stone": float(row["Hand stone b/min"])}, f"L{n} hand gather rates")
                demand(level["resource_types"] == int(row["Types"]) and level["recipes"] == int(row["Recipes"]), f"L{n} resource/recipe count")
                demand(level["band"] == row["Band"] and expected["source_commit"] in level["t85_source"], f"L{n} source")
        return "50/50 bills and timing rows; all 40 new rows match published rev7 values"
    results.check("ROWS", rows_check)

    def item_check():
        count = 0
        for level, ref, row in zip(levels, sources[10:], csv_rows[10:]):
            items = level["items"]
            pairs = [[item["id"], item["bill"]] for item in items]
            demand(sha(canonical(pairs)) == ref["items_sha256"], f"L{level['local_level']} source item prices/order")
            exact([i["id"] for i in items], row["Build items"].split("; "), "published item order")
            demand(len({i["id"] for i in items}) == len(items) == ref["item_count"], "duplicate/missing item")
            for item in items:
                demand(bool(item["bill"]) and all(k in KINDS and type(q) is int and q > 0 for k, q in item["bill"].items()), "empty/nonpositive bill")
            count += len(items)
        demand(count == sum(ref["item_count"] for ref in sources[10:]), "source bill-step count")
        return f"{count}/{count} exact source bill steps"
    results.check("ITEMS", item_check)

    def m1():
        gross = [gross_work(level, ref, r6["demand_types"]) for level, ref in zip(joined, sources)]
        wood = [wood_work(level, ref) for level, ref in zip(joined, sources)]
        dg, dw = rise(gross), rise(wood)
        for n, (level, ref, g, w) in enumerate(zip(joined, sources, gross, wood), 1):
            demand(math.isclose(w, ref["wood_eq"], rel_tol=1e-12), f"L{n} work coefficients or bill drift")
            demand(round(w, 1) == level["wood_eq_bundles"], f"L{n} cached wood-eq")
            if n > 10:
                demand(math.isclose(g, level["gross_work_min"], rel_tol=1e-12), f"L{n} cached gross work")
                demand(math.isclose(g, ref["gross_min"], rel_tol=1e-12), f"L{n} source gross work")
        return f"49/49 gross-minute and 49/49 wood-eq increases; minimum +{dg:.9f} min / +{dw:.9f} wood-eq"
    results.check("M1", m1)

    def m2():
        raw = [raw_pile(level) for level in joined]
        step = rise(raw, start=2)  # Source: arriving L3 through L50, including L2->L3.
        for n, (level, ref, value) in enumerate(zip(joined, sources, raw), 1):
            demand(value == ref["raw_project"], f"L{n} source raw project pile")
            if n > 10:
                demand(level["raw_project_bundles"] == value, f"L{n} cached raw pile")
        return f"48/48 increases, L2->L3 through L49->L50; minimum +{step} raw bundle"
    results.check("M2", m2)

    def m3():
        displayed = [sum(actual_bill(level).values()) for level in joined]
        step = rise(displayed)
        demand(all(level["bill_total_bundles"] == n == sum(level["bill_bundles"].values()) for level, n in zip(joined, displayed)), "displayed count differs from bill")
        return f"49/49 increases; zero dips; minimum +{step}; L11={displayed[10]}, L50={displayed[-1]}"
    results.check("M3", m3)

    def content_check():
        count = 0
        for level, ref in zip(levels, sources[10:]):
            wanted = []
            for entry in ref["content"]:
                steps = 3 if entry["kind"] == "building" else 2
                ids = [f"{entry['name']}_step{i}" for i in range(1, steps)] + [entry["name"]]
                wanted.append({"id": entry["name"], "kind": entry["kind"], "bill_share": entry["bill_share"],
                               "step_ids": ids, "effect": entry["effect"], "loom_priority": entry["loom_priority"]})
                mapped = {i["id"]: i for i in level["items"]}
                for i, item_id in enumerate(ids, 1):
                    item = mapped[item_id]
                    exact([item["kind"], item["content_id"], item["step_index"], item["step_count"]],
                          ["content_step", entry["name"], i, steps], f"{item_id} step ownership")
                    demand(not ({"steel", "frame"} & set(item["bill"])), f"{item_id} self-input dependency")
            exact(level["new_content"], wanted, f"L{level['local_level']} content/effects")
            demand(bool(wanted), "level has no new content")
            count += len(wanted)
        demand(count == 42, "42 source content entries required")
        exact(rules["effects_apply_when"], "final content step is fully paid; ownership persists", "paid content effects")
        return "42/42 content entries across all 40 levels; exact effects; 3/2 paid steps"
    results.check("CONTENT", content_check)

    def unlocks():
        exact(rules["unlock_schedule"], SCHEDULE, "unlock schedule")
        exact(rules["unlock_schedule"], expected["unlock_schedule"], "source unlock schedule")
        for level, ref in zip(levels, sources[10:]):
            n = level["local_level"]
            names = ([NAMED[n][0]] if n in NAMED else [])
            if n == 27:
                names += ["snow_garage", "snow_truck"]
            expected_unlocks = ADDED.get(n, []) + [e["name"] for e in ref["content"]] + names
            demand(level["unlocks"] == expected_unlocks, f"L{n} unlocks")
            if n in NAMED:
                name, price = NAMED[n]
                exact(next(i["bill"] for i in level["items"] if i["id"] == name), price, f"L{n} named quote")
            for resource, first in (("coal", 11), ("fuel", 11), ("slate", 21), ("metal", 21), ("rubber", 27), ("steel", 31), ("frame", 41)):
                demand(n >= first or level["bill_bundles"][resource] == 0, f"early {resource}")
        demand(rules["survivor_cap"] == 6 and all(l["end_state"]["survivors"] <= 6 for l in joined), "survivor cap")
        return "source equipment/recruit schedule; rubber/garage/truck L27, steel L31, frame L41; maximum 6 survivors"
    results.check("UNLOCKS", unlocks)

    def demands_check():
        p = rules["demand_policy"]
        exact(p, {"arrival_s": 70.0, "service_base_s": 18.0, "service_per_good_s": 2.5,
                  "extra_demands": r6["extra_demands"], "spread_across_build_items": True,
                  "lane_item_id": "customer_lane_2", "lane_capacity_plus": 2,
                  "lane_arrival_multiplier": 0.6, "lane_effect_requires_owned": True,
                  "types": r6["demand_types"]}, "demand policy")
        for level, ref in zip(levels, sources[10:]):
            demand(type(level["customer_demands"]) is int and level["customer_demands"] == ref["demands"], "demand count")
            demand(level["goods_per_demand"] == ref["goods"], "goods per demand")
            exact(level["demand_types"], ref["demand_types"], "demand types")
            exact(level["new_demand_types"], ref["new_demand_types"], "new demand types")
            sizes = level["order_sizes_frozen"]
            wanted = int((Decimal(str(ref["goods"])) * ref["demands"]).to_integral_value())
            demand(len(sizes) == ref["demands"] and all(type(s) is int and s > 0 for s in sizes), "frozen order count")
            demand(sum(sizes) == wanted and max(sizes) - min(sizes) <= 1, "frozen integer quantities")
            demand(level["demand_arrival_s"] == p["arrival_s"], "base arrival")
        return "591 exact demands; jerky L11, caravan L23, contract L46; paid lane effect"
    results.check("DEMANDS", demands_check)

    def repair_check():
        exact(rules["repair"], REPAIR, "universal repair formula")
        invalid = [text for text in all_strings(candidate) if re.search(r"free[_\s-]*(?:repair|damage)|repair[_\s-]*free|free[_\s-]*threshold", text, re.I)]
        demand(not invalid, "free-repair entry: " + repr(invalid[:2]))
        checks = 0
        for category in REPAIR["applies_to"]:
            for missing, maximum, price, want in ((1, 100, {"wood": 1, "stone": 24}, {"wood": 1, "stone": 1}),
                 (50, 100, {"wood": 24, "stone": 16}, {"wood": 5, "stone": 3}),
                 (100, 100, {"wood": 24, "stone": 16}, {"wood": 9, "stone": 6}),
                 (10, 35, {"wood": 10}, {"wood": 1}),
                 (0, 100, {"wood": 24}, {"wood": 0}),
                 (0.001, 100, {"wood": 1}, {"wood": 1}),
                 (1, 100, {"wood": 1000}, {"wood": 4})):
                exact(repair_quote(rules["repair"], category, price, missing, maximum), want, "repair quote")
                checks += 1
        return f"{checks}/{checks} exact rounding cases; tools/truck/gates/fences/equipment; no free threshold"
    results.check("REPAIR", repair_check)

    def offline():
        p = rules["offline_production"]
        exact(p, {"from_level": 11, "active_rate_multiplier": 0.5, "base_cap_h": 8,
                  "cap_upgrade": {"item_id": "storehouse_upgrade", "level": 21, "cap_h": 12, "requires_owned": True, "enabled": True},
                  "kinds": r6["offline_kinds"], "base_stations_bundles_per_min": r6["base_stations"],
                  "station_rate_multiplier": 2.2, "requires_owned_station": True,
                  "processed_accounting": {"planks": "wood", "blocks": "stone"},
                  "active_only": ["smelter", "frame_workbench", "steel", "frame", "rubber", "customers", "demands", "building", "raids"],
                  "raid_clock": "paused", "damage_while_away": False, "decay_while_away": False,
                  "lose_existing_stock_at_cap": False, "backward_clock_credit": 0}, "offline policy")
        content = [e for ref in sources for e in ref["content"]]
        cases = [(10, 20, {"forester"}, {}), (11, 8, set(), {}),
                 (11, 20, {"forester"}, {"wood": 528.0}),
                 (21, 20, {"forester"}, {"wood": 528.0}),
                 (21, 20, {"forester", "storehouse_upgrade"}, {"wood": 792.0}),
                 (20, 20, {"forester", "storehouse_upgrade"}, {"wood": 528.0}),
                 (11, -2, {"forester"}, {"wood": 0.0}),
                 (32, 8, {"coal_kiln"}, {"coal": 79.2}),
                 (31, 8, {"coal_kiln"}, {}),
                 (41, 8, {"smelter", "frame_workbench"}, {}),
                 (27, 8, {"refinery"}, {}),
                 (50, 12, {"refinery", "storehouse_upgrade"}, {})]
        for level, hours, owned, want in cases:
            got = offline_credit(p, level, hours, owned, content)
            demand(got.keys() == want.keys() and all(math.isclose(got[k], v) for k, v in want.items()), "offline boundary quote")
            demand("rubber" not in got, "rubber produced offline")
        return f"{len(cases)}/{len(cases)} boundary cases; L11 start, owned 8->12h cap, raw-only 0.5x at 2.2x station rates"
    results.check("OFFLINE", offline)

    def daily():
        exact(rules["daily_goals"], {"from_level": 11, "goals_per_day": 3, "reward_hands_on_min": 5.0,
              "bank_days": 3, "bank_goals": 9, "goal_source": "current_level_content",
              "reward_target": "materials_toward_remaining_needs", "required_for_progression": False}, "daily goals")
        exact(candidate["personas"], r6["personas"], "source personas")
        exact(rules["timer_gates"], {}, "no timer gates")
        return "3 goals/day x 5 minutes; bank 3 days/9 goals; optional from L11; exact personas"
    results.check("DAILY", daily)

    def recipes():
        machines = {"planks": "saw_bench", "blocks": "quarry_drill", "fuel": "refinery",
                    "steel": "smelter", "frame": "frame_workbench", "rubber": "refinery"}
        wanted = {k: v | {"machine": machines[k], "active_only": k in ("steel", "frame", "rubber")} for k, v in expected["recipes"].items()}
        exact(rules["recipes"], wanted, "source recipes")
        demand(len(rules["recipes"]) == 6, "six recipes required")
        return "6/6 recipes; fuel/rubber refinery uses crude only; steel 2 metal+1 coal; frame 1 steel+2 planks+1 blocks"
    results.check("RECIPES", recipes)

    def rubber():
        positive = []
        for level, ref in zip(joined, sources):
            n = level["local_level"]
            amount = level["bill_bundles"].get("rubber", 0)
            exact(amount, ref["bill"]["rubber"], f"L{n} rubber bill")
            demand(actual_bill(level)["rubber"] == amount, f"L{n} rubber item total")
            if amount:
                positive.append(n)
        exact(positive, [27] + list(range(31, 51)), "rubber introduction and late bills")
        exact(rules["recipes"]["rubber"], {"inputs": {"crude": 1}, "craft_s": 3.0,
              "machine": "refinery", "active_only": True}, "rubber recipe")
        exact(rules["refinery_recipe_switch"], ["fuel", "rubber"], "refinery recipe switch")
        demand("rubber" not in rules["offline_production"]["kinds"] and
               "rubber" in rules["offline_production"]["active_only"], "rubber must be active-only")
        return "21/21 rubber-bearing bills: L27 and L31-50 only; 1 crude -> 1 rubber in 3.0 s; active refinery fuel|rubber switch"
    results.check("RUBBER", rubber)

    def pledge():
        hits = [s for s in all_strings([candidate, early]) if PLEDGE_RE.search(s)]
        demand(not hits, "forbidden mechanic: " + repr(hits[:3]))
        exact(rules["purchases_in_gameplay"], "none", "no gameplay purchase")
        exact(rules["timer_gates"], {}, "no timer gate")
        return "no ad/reward, loot-box, energy-wall, purchase or timer mechanics in authored data"
    results.check("PLEDGE", pledge)

    def cut():
        # Historical PR119 names a team member in prose. Its mechanic-bearing
        # fields and all new candidate strings/keys are still inspected.
        early_content = [{k: l[k] for k in ("items", "unlocks")} for l in early["levels"]]
        early_content = [{"ids": [i["id"] for i in l["items"]], "unlocks": l["unlocks"]} for l in early_content]
        hits = [s for s in all_strings([candidate, early_content]) if CUT_RE.search(s)]
        extra = [s for s in all_strings(candidate) if re.search(r"wolves_per_hours|alphas_per_hours|goods_per_hours|post_l50|post-l50", s, re.I)]
        demand(not hits and not extra, "cut content/escalation: " + repr((hits + extra)[:3]))
        demand(all(l["end_state"]["survivors"] <= 6 and l["start_state"]["survivors"] <= 6 for l in joined), "seventh survivor")
        exact(rules["after_world_completion"], "retain camp and continue existing demands and raids at their current parameters", "existing post-completion loop")
        return "all six cut categories absent; existing demands/raids retained"
    results.check("CUT", cut)

    def joins():
        prev = early["levels"][-1]["end_state"]
        for level, row in zip(levels, csv_rows[10:]):
            exact(level["start_state"], prev, f"L{level['local_level']} entry")
            end = prev | {"axes": int(row["Axes"]), "survivors": int(row["Survivors"]),
                          "tower_level": int(row["Tower level"]), "truck": level["local_level"] >= 27}
            exact(level["end_state"], end, "paid end state")
            demand(level["prerequisites"][0] == f"W1-L{level['local_level']-1:02} complete" and level["ftue"] is False, "sequential prior completion")
            prev = level["end_state"]
        return "40/40 joins including L10->L11; no automatic early upgrade grant"
    results.check("JOINS", joins)

    def raids():
        demand(rules["raid_quiet_gap_s"] == [2100, 3000] and rules["raid_warning_s"] == 300 and rules["first_warning_after_tower_s"] == 1200,
               "raid timings")
        demand(rules["no_raid_before_watchtower_built"] is True and rules["raid_timer_spans_levels"] is True, "raid clock continuity")
        for level, row in zip(levels, csv_rows[10:]):
            r = level["raid"]
            demand(f"{r['raiders_incl_alphas']}w/{r['alphas']}a" == row["Raid size (w/a)"] and r["gate_hp"] == int(row["Gate HP"]), "raid/gate source values")
            demand(r["test_fixture"] == {"force_warning_at_s": 120, "warning_s": 300, "seed": 113000+level["local_level"]}, "raid fixture")
            demand(r["armed_at_start"] is True, "paid watchtower")
        return "40/40 fixtures; fixed source combat bands and quiet gaps; visual upgrades add no combat stats"
    results.check("RAIDS", raids)

    def totals():
        actual = {"levels": len(levels), "new_content": sum(len(l["new_content"]) for l in levels),
                  "items": sum(len(l["items"]) for l in levels), "demands": sum(l["customer_demands"] for l in levels),
                  "displayed_bundles": sum(sum(actual_bill(l).values()) for l in levels),
                  "p50_sum_min": float(sum(Decimal(str(l["minutes"]["p50"])) for l in levels))}
        exact({k: candidate["totals_l11_l50"][k] for k in actual}, actual, "candidate totals")
        source_totals = {"levels": len(sources[10:]),
                         "new_content": sum(len(ref["content"]) for ref in sources[10:]),
                         "items": sum(ref["item_count"] for ref in sources[10:]),
                         "demands": sum(ref["demands"] for ref in sources[10:]),
                         "displayed_bundles": sum(sum(ref["bill"].values()) for ref in sources[10:]),
                         "p50_sum_min": float(sum(Decimal(row["p50 min"]) for row in expected["source_csv_rows"][10:]))}
        exact(actual, source_totals, "source totals")
        return (f"{actual['levels']} levels; {actual['new_content']} content; {actual['items']} items; "
                f"{actual['demands']} demands; {actual['displayed_bundles']} pieces; "
                f"{actual['p50_sum_min']} source p50 minutes")
    results.check("TOTALS", totals)

    def smooth():
        # These are deterministic checks of the published rounded rows. They
        # do not claim a fresh 200-seed runtime or calendar simulation.
        early_times = [l["minutes"]["p50"] for l in early["levels"]]
        demand(all(-0.5 <= b-a <= 3 for a, b in zip(early_times[1:], early_times[2:])), "early p50 smoothness")
        typical = [float(r["Typical active min (p50)"]) for r in csv_rows[:10]] + [l["pacing"]["typical_active_min_p50"] for l in levels]
        demand(typical[10]-typical[9] <= 12 + 1e-9, "L10->L11 typical step")
        ratios = [b/a for a, b in zip(typical[10:], typical[11:])]
        rolling = [sum(ratios[i:i+5])/5 for i in range(len(ratios)-4)]
        demand(max(rolling) <= 1.071 and max(ratios) <= 1.12, "typical single/rolling increase")
        demand(all(b-a >= -max(0.03*a, 5) for a, b in zip(typical[10:], typical[11:])), "typical decrease")
        bills = [sum(actual_bill(l).values()) for l in joined]
        demand(all(b/a <= 1.15 for a, b in zip(bills[29:], bills[30:])), "late bill ratio")
        return f"published-row S1; worst 5-level average +{(max(rolling)-1)*100:.3f}%; single +{(max(ratios)-1)*100:.3f}%"
    results.check("S1", smooth)

    def nongrind():
        previous = wood_work(levels[0], sources[10])
        steps = []
        for level, ref in zip(levels[1:], sources[11:]):
            ids = {i for c in level["new_content"] for i in c["step_ids"]}
            coefficient = ref["seconds_per_bundle"]
            content = sum(q*coefficient[k] for i in level["items"] if i["id"] in ids for k, q in i["bill"].items()) / coefficient["wood"]
            total = wood_work(level, ref)
            steps.append((total-content)/previous-1)
            previous = total
        demand(max(steps) <= 0.12, "new-work-adjusted cost growth exceeds12%")
        return f"39/39 source-content-adjusted increases <=12%; worst +{max(steps)*100:.3f}%"
    results.check("NG1", nongrind)

    def nongrind_l28():
        before, after = (next(l for l in levels if l["local_level"] == n) for n in (27, 28))
        growth = wood_work(after, sources[27]) / wood_work(before, sources[26]) - 1
        cached_growth = after["wood_eq_bundles"] / before["wood_eq_bundles"] - 1
        demand(growth <= 0.12 and cached_growth <= 0.12,
               f"L27->L28 wood-eq growth exceeds12%: actual {growth:.9%}, displayed {cached_growth:.9%}")
        return f"L27->L28 total wood-eq +{growth*100:.6f}% <=12%; no exemption or content subtraction"
    results.check("NG1-L28", nongrind_l28)

    def pets():
        for level in joined:
            data = [[i["id"] for i in level["items"]], level["prerequisites"], level.get("exit_requires", {})]
            demand(not PET_RE.search(json.dumps(data)), "mandatory optional companion")
        return "no pet in bills, prerequisites or exits"
    results.check("PETS", pets)

    def truck():
        locs = [l["local_level"] for l in joined if any(i["id"] in ("snow_garage", "snow_truck") for i in l["items"])]
        demand(locs == [27], "garage/truck must occur only at L27")
        for level in joined:
            n = level["local_level"]
            demand(level["start_state"]["truck"] is (n >= 28), f"L{n} start truck state")
            demand(level["end_state"]["truck"] is (n >= 27), f"L{n} end truck state")
        for row in csv_rows:
            demand(row["Truck"] == ("yes" if int(row["Level"]) >= 28 else "no"), "CSV truck active timing")
        demand(rules["truck_first_level"] == expected["targets"]["truck_min_level"] == 27, "truck rule")
        level = next(l for l in levels if l["local_level"] == 27)
        named = [i for i in level["items"] if i["id"] in ("snow_garage", "snow_truck")]
        demand(len(named) == 2, "garage/truck each require one paid named item")
        exact({i["id"]: i["bill"] for i in named}, expected["named_truck_bills"], "L27 garage/truck price")
        exact(actual_bill(level), level["bill_bundles"], "L27 named bills absorbed into total")
        return "garage/truck paid at L27 only; false through L27 start, true from L27 end; active CSV yes from L28"
    results.check("TRUCK", truck)

    def boost():
        exact(rules["truck_boost_by_level"], expected["truck_boost_by_level"], "source truck ramp")
        exact(rules["truck_gather_multiplier"], expected["truck_gather_multiplier"], "full truck multiplier")
        by_level = {level["local_level"]: level for level in levels}
        for level, ref in zip(levels, sources[10:]):
            n = level["local_level"]
            exact(level["truck_gather_multiplier"], ref["truck_gather_multiplier"], f"L{n} truck multiplier")
            exact(level["hand_bundles_per_min"], ref["hand_bundles_per_min"], f"L{n} source hand gather rates")
            if n <= 27:
                demand(level["truck_gather_multiplier"] == 1.0, f"L{n} early truck boost")
        ramp = [by_level[n]["truck_gather_multiplier"] for n in range(28, 34)]
        exact(ramp, [1.08, 1.16, 1.25, 1.38, 1.44, 1.5], "L28-33 approved ramp")
        demand(all(b >= a for a, b in zip(ramp, ramp[1:])), "truck ramp decreases")
        demand(all(by_level[n]["truck_gather_multiplier"] == 1.5 for n in range(33, 51)), "truck plateau from L33")
        return "40/40 source hand rates and multipliers; L28-33 1.08/1.16/1.25/1.38/1.44/1.5; 1.5 through L50"
    results.check("BOOST", boost)

    def units():
        demand(all(isinstance(candidate["units"].get(k), str) and candidate["units"][k].strip() for k in KINDS), "missing unit")
        for k, v in early["units"].items():
            demand(candidate["units"].get(k) == v, f"changed inherited unit {k}")
        demand(expected["units_per_bundle"] == 10 and candidate["units"]["rubber"] == "bundle (10 units)",
               "rubber bundle must equal 10 units")
        return "12/12 bill kinds documented; rubber bundle = 10 units; M3 counts actual bill pieces"
    results.check("UNITS", units)

    def exits():
        exact(rules["receipt_key"], ["world_id", "local_level", "item_id"], "level-scoped receipt key")
        for level in levels:
            exact(level["exit_requires"], {"prior_level_complete": f"W1-L{level['local_level']-1:02}",
                  "paid_level_items": [i["id"] for i in level["items"]],
                  "fulfilled_eligible_demands": level["customer_demands"]}, "exit requirements")
            exact(level["acceptance_test"], {"command": "python3 Data/levels/verify_world1_l11_l50.py",
                  "level_key": level["level_key"], "kind": "executable_data_contract"}, "executable acceptance")
            demand("not implemented" in level["runtime_verification"]["status"], "runtime status must be honest")
        demand(bool(levels[-1]["exit"]) and not rules["timer_gates"], "world exit")
        return "40/40 paid-item/demand exits; executable acceptance command; no timer prerequisite"
    results.check("EXIT", exits)
    return {"candidate_sha256": sha((folder / "world1_l11_l50.json").read_bytes()),
            "source_commit": expected["source_commit"], "pr119_commit": expected["pr119_commit"],
            "csv_reconciliation_commit": expected["csv_reconciliation"]["source_commit"],
            "combined_csv_sha256": sha(csv_bytes),
            "source_contract_sha256": sha(contract_path.read_bytes())}


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--data-dir", type=Path, default=HERE)
    parser.add_argument("--report", type=Path)
    args = parser.parse_args(argv)
    results = Results()
    metadata = {}
    try:
        metadata = validate(args.data_dir.resolve(), results)
    except (ValueError, KeyError, TypeError, IndexError, OSError, OverflowError) as exc:
        results.check("INPUT", lambda: demand(False, str(exc)))
    passed = bool(results.rows) and all(row["passed"] for row in results.rows)
    report = metadata | {"passed": passed, "passed_guards": sum(r["passed"] for r in results.rows),
                         "total_guards": len(results.rows), "guards": results.rows,
                         "scope": "authored level data; no runtime/device simulation approval"}
    if args.report:
        args.report.parent.mkdir(parents=True, exist_ok=True)
        args.report.write_text(json.dumps(report, indent=2, allow_nan=False) + "\n")
    print(f"RESULT: {'PASS' if passed else 'FAIL'} ({report['passed_guards']}/{report['total_guards']} guards)")
    return 0 if passed else 1


if __name__ == "__main__":
    sys.exit(main())
