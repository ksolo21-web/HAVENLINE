#!/usr/bin/env python3
"""Regenerate the data-only L11–50 contract from immutable T85 rev 7 sources.

This does not recalibrate the economy or modify L1–10. Fetch the pinned source
commit before running, or pass --source-dir containing its five exact files.
--check is read-only and exits nonzero for a changed source or generated output.
"""
from completion_presentation import apply_card, cards, early_source_bytes

import argparse
import copy
import csv
import hashlib
import io
import json
import re
import subprocess
import sys
from decimal import Decimal
from pathlib import Path
from types import ModuleType

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
SOURCE_SHA = "ca21ddd39b9c6659b492fc196e8892597fa8c4b6"
EARLY_SHA = "18f8dc3b9a45c294867b45fdfe90a898d9d2b358"
# Publication-only corrections approved after the frozen JSON was generated.
# Keep SOURCE_SHA and JSON provenance intact; these four cells affect only CSV.
CSV_RECONCILIATION_SHA = "8f9149b7e0c65e1602f6f8917749594148b6edec"
CSV_RECONCILIATION_CELLS = {
    2: {"Typical active min (p50)": "12.0"},
    3: {"Typical active min (p50)": "13.0"},
    10: {
        "Typical active min (p50)": "20.3",
        "Source": "PROPOSED curve; published minutes pinned to PR #119 @18f8dc3b "
                  "(T85 rev 7 L10 is the fuel depot and cargo apron; garage and truck unlock at L27); "
                  "source T85 rev 7 @" + CSV_RECONCILIATION_SHA[:8],
    },
}
SOURCE_HASHES = {
    "sim/economy_sim.py": "dd817f0480c917d1b5ff0c91be3e5f3f7168531ea7f4857fe18ce5d83b20b90a",
    "sim/economy_w1.json": "113d161a52c53c7540ff37324affa937307f18bbbc0f45e5ebc34d2f0fbc0b0a",
    "sim/economy_w1_levels.csv": "4b9a13515e989b52d62c28e5e4049cda2dca852920833815d833a6528c8d4c01",
    "Docs/Design/T85-world1-economy-model.md": "243bf0404700e1189b8f69da88b5559f23ec84a361113a679b6bf18a08b580b9",
    "Docs/Design/T85-rev6-loom-asset-list.md": "a989fe996f23474667ec0b43f616863091dabea1b787408ae627b6528a554c75",
}
EARLY_HASHES = {
    "Data/levels/world1_l01_l10.json": "d6975dd2dc3de112a31d7d42bff9853e0a6e236e70913efb7c6153f0168b5a74",
    "Data/levels/t85_rev4_1_w1_l01_l10.csv": "ee2a42294c371d668817848c17a1e3d2cef62f2d4cd0a057c7a1455318b4b937",
    "Data/levels/verify_world1_l01_l10.py": "49829846659aa3f68b293422fe807e5f32136d83239ebab8133f35ddf76b45a7",
    "Docs/Design/L1-10-level-spec.md": "d54cdc135e978cd0cdf4f307f968c9571a3433a0a58c6e2df756b1e21f611db9",
}


def load_source(source_dir=None):
    """Return verified source bytes, module, inputs, frozen model, CSV rows."""
    blobs = {}
    for name, expected in SOURCE_HASHES.items():
        if source_dir is None:
            try:
                data = subprocess.check_output(
                    ["git", "show", f"{SOURCE_SHA}:{name}"], cwd=ROOT,
                    stderr=subprocess.PIPE,
                )
            except subprocess.CalledProcessError as exc:
                raise ValueError(
                    f"Missing source {SOURCE_SHA}:{name}; fetch that commit or use --source-dir"
                ) from exc
        else:
            data = (Path(source_dir) / name).read_bytes()
        if hashlib.sha256(data).hexdigest() != expected:
            raise ValueError(f"Source hash mismatch: {name}")
        blobs[name] = data
    inputs = json.loads(blobs["sim/economy_w1.json"])
    bill = inputs["proposed"]["bill"]
    if set(bill.get("frozen_scale", {})) != {str(i) for i in range(1, 51)}:
        raise ValueError("Frozen L1–50 scale is required; recalibration is forbidden")
    if bill.get("post_polish_from"):
        raise ValueError("Source asks for a refit instead of frozen generation")
    module = ModuleType("_havenline_t85_rev7")
    module.__file__ = str(Path(source_dir or ROOT) / "sim/economy_sim.py")
    exec(compile(blobs["sim/economy_sim.py"], module.__file__, "exec"), module.__dict__)
    model = module.Model(copy.deepcopy(inputs))
    rows = list(csv.DictReader(io.StringIO(blobs["sim/economy_w1_levels.csv"].decode())))
    if [int(r["Level"]) for r in rows] != list(range(1, 51)):
        raise ValueError("Source CSV must cover exactly L1–50")
    for lv, row in zip(model.levels, rows):
        if lv["bill"] != {k: int(row[f"Bill {k} (b)"]) for k in module.DISPLAY}:
            raise ValueError(f"Frozen model/CSV bill mismatch at L{lv['level']}")
        if [n for n, _ in lv["items"]] != row["Build items"].split("; "):
            raise ValueError(f"Frozen model/CSV build-order mismatch at L{lv['level']}")
    return blobs, module, inputs, model, rows


def combined_csv(rows):
    """Copy the approved early rows and publication corrections, without retuning.

    Kaleb resolved the ten early timing-cell disagreements in favour of PR119.
    Its 34 existing columns initially take precedence. The subsequent design
    review retains the three corrected typical-active cells and adopts
    8f9149b7's L10 source wording and publication citation. All other cells keep their approved provenance;
    L11–50 and the frozen generated JSON remain unchanged.
    """
    early_csv = HERE / "t85_rev4_1_w1_l01_l10.csv"
    early_rows = list(csv.DictReader(io.StringIO(early_csv.read_text())))
    if [int(r["Level"]) for r in early_rows] != list(range(1, 11)):
        raise ValueError("PR119 CSV must cover exactly L1–10")
    if not set(early_rows[0]) <= set(rows[0]):
        raise ValueError("Combined CSV cannot discard a PR119 column")
    joined = [dict(row) for row in rows]
    for row, authoritative in zip(joined, early_rows):
        row.update(authoritative)
    for number, corrections in CSV_RECONCILIATION_CELLS.items():
        joined[number - 1].update(corrections)
    stream = io.StringIO(newline="")
    writer = csv.DictWriter(stream, fieldnames=list(rows[0]), lineterminator="\r\n")
    writer.writeheader()
    writer.writerows(joined)
    return stream.getvalue().encode("utf-8")


def frozen_order_sizes(goods, count):
    """Retain v2's integer presentation: nearest total, larger orders first."""
    total = int((Decimal(str(goods)) * count).to_integral_value())
    base, extra = divmod(total, count)
    return [base + int(i < extra) for i in range(count)]


def repair_rule():
    # Preserve the previously accepted PR #118 universal repair policy.
    return {
        "formula": "ceil(0.35 * level_price * missing / max)",
        "fraction": 0.35,
        "applies_to": ["tools", "truck", "gates", "fences", "equipment"],
        "rounding": "ceil_per_material",
        "level_price": "current_item_level_price",
    }


def rules_from_source(inputs):
    p, r6 = inputs["proposed"], inputs["proposed"]["rev6"]
    machine = {"planks": "saw_bench", "blocks": "quarry_drill", "fuel": "refinery",
               "steel": "smelter", "frame": "frame_workbench", "rubber": "refinery"}
    return {
        "raid_quiet_gap_s": [p["raid"]["repeat_min_s"], p["raid"]["repeat_max_s"]],
        "raid_timer_spans_levels": True,
        "raid_warning_s": 300,
        "first_warning_after_tower_s": 1200,
        "no_raid_before_watchtower_built": True,
        "repair": repair_rule(),
        "rebuy": "Original equipment base price (Kaleb Q-B); truck uses its L27 bill: 32 metal + 24 fuel + 24 rubber + 12 coal",
        "purchases_in_gameplay": "none",
        "pets": "optional; never in a bill or exit",
        "truck_first_level": p["unlocks"]["truck_level"],
        "truck_boost_by_level": p["truck_boost_by_level"],
        "truck_gather_multiplier": p["truck_gather_multiplier"],
        "refinery_recipe_switch": ["fuel", "rubber"],
        "survivor_cap": max(p["unlocks"]["survivors"].values()),
        "receipt_key": ["world_id", "local_level", "item_id"],
        "effects_apply_when": "final content step is fully paid; ownership persists",
        "order_eligibility": "Only currently obtainable goods, with a reachable producer and attainable full input route; reevaluate after an outage",
        "offline_production": {
            "from_level": r6["offline_from_level"],
            "active_rate_multiplier": r6["offline_rate"],
            "base_cap_h": r6["offline_cap_h"],
            "cap_upgrade": {"item_id": "storehouse_upgrade", "level": 21, "cap_h": 12,
                            "requires_owned": True, "enabled": r6["storehouse_on"]},
            "kinds": r6["offline_kinds"],
            "base_stations_bundles_per_min": r6["base_stations"],
            "station_rate_multiplier": r6["station_rate_mult"],
            "requires_owned_station": True,
            "processed_accounting": {"planks": "wood", "blocks": "stone"},
            "active_only": ["smelter", "frame_workbench", "steel", "frame", "rubber", "customers", "demands", "building", "raids"],
            "raid_clock": "paused",
            "damage_while_away": False,
            "decay_while_away": False,
            "lose_existing_stock_at_cap": False,
            "backward_clock_credit": 0,
        },
        "daily_goals": {
            "from_level": r6["offline_from_level"],
            "goals_per_day": r6["daily_goals_per_day"],
            "reward_hands_on_min": r6["daily_goal_hands_on_min"],
            "bank_days": r6["daily_bank_days"],
            "bank_goals": r6["daily_bank_days"] * r6["daily_goals_per_day"],
            "goal_source": "current_level_content",
            "reward_target": "materials_toward_remaining_needs",
            "required_for_progression": False,
        },
        "demand_policy": {
            "arrival_s": p["demands"]["arrival_s"],
            "service_base_s": p["demands"]["service_s"],
            "service_per_good_s": p["demands"]["service_per_good_s"],
            "extra_demands": r6["extra_demands"],
            "spread_across_build_items": r6["spread_demands"],
            "lane_item_id": "customer_lane_2",
            "lane_capacity_plus": r6["lane_capacity_plus"],
            "lane_arrival_multiplier": r6["lane_arrival_mult"],
            "lane_effect_requires_owned": True,
            "types": r6["demand_types"],
        },
        "recipes": {
            kind: {"inputs": r["inputs"], "craft_s": r["craft_s"], "machine": machine[kind],
                   "active_only": kind in ("steel", "frame") or r.get("active_only", False)}
            for kind, r in p["recipes"].items()
        },
        "unlock_schedule": p["unlocks"],
        "timer_gates": r6["timer_gates"],
        "after_world_completion": "retain camp and continue existing demands and raids at their current parameters",
        "world_exit": "Record the World 1 milestone once; future world travel requires released content",
    }


def generate(source_dir=None):
    blobs, module, inputs, model, rows = load_source(source_dir)
    for name, expected in EARLY_HASHES.items():
        payload = early_source_bytes(ROOT / name) if name.endswith("world1_l01_l10.json") else (ROOT / name).read_bytes()
        if hashlib.sha256(payload).hexdigest() != expected:
            raise ValueError(f"PR #119 identity failed: {name}")
    presentation = cards()
    early = json.loads((HERE / "world1_l01_l10.json").read_bytes())
    units = copy.deepcopy(early["units"])
    for kind in module.DISPLAY:
        units.setdefault(kind, "bundle (T85 accounting; no new display conversion asserted)")
    units["rubber"] = f"bundle ({model.c['units_per_bundle']} units)"
    truck_level = inputs["proposed"]["unlocks"]["truck_level"]
    levels = []
    previous = copy.deepcopy(early["levels"][-1]["end_state"])
    for lv, row in zip(model.levels[10:], rows[10:]):
        L = lv["level"]
        content = model.content_at(L)
        contents, owners = [], {}
        for entry in content:
            name = entry["name"]
            count = 3 if entry["kind"] == "building" else 2
            step_ids = [f"{name}_step{i}" for i in range(1, count)] + [name]
            contents.append({"id": name, "kind": entry["kind"], "bill_share": entry["bill_share"],
                             "step_ids": step_ids, "effect": entry["effect"],
                             "loom_priority": entry["loom_priority"]})
            for i, item_id in enumerate(step_ids, 1):
                owners[item_id] = {"content_id": name, "step_index": i, "step_count": count}
        items = []
        for item_id, bill in lv["items"]:
            item = {"id": item_id, "bill": bill,
                    "source": f"T85 rev 7 @{SOURCE_SHA} Model._level({L})"}
            if item_id in owners:
                item.update({"kind": "content_step", **owners[item_id]})
            elif "_project_" in item_id:
                item["kind"] = "project"
            else:
                item["kind"] = "named_unlock"
            items.append(item)
        end = previous | {"axes": int(row["Axes"]), "survivors": int(row["Survivors"]),
                          "tower_level": int(row["Tower level"]), "truck": L >= truck_level}
        material_unlocks = {11: ["coal", "fuel"], 21: ["slate", "metal"],
                            truck_level: ["rubber"], 31: ["steel"], 41: ["frame"]}.get(L, [])
        named_unlocks = [i["id"] for i in items if i["kind"] == "named_unlock"]
        raids = re.fullmatch(r"(\d+)w/(\d+)a", row["Raid size (w/a)"])
        if not raids:
            raise ValueError(f"Invalid source raid identity L{L}")
        level = {
            "level_key": f"W1-L{L:02}", "world_id": "world_01", "local_level": L,
            "campaign_ordinal": L, "band": row["Band"],
            "target_build": "Dec 31 content priority" if L <= 15 else "World 1 launch content; delivery date unassigned",
            "goal": "Complete " + ", ".join(e["id"] for e in contents),
            "bill_bundles": lv["bill"], "bill_total_bundles": int(row["Bill total (b)"]),
            "raw_equiv_bundles": lv["raw_equiv"], "raw_project_bundles": lv["raw_project"],
            "wood_eq_bundles": float(row["Wood-eq (b)"]), "gross_work_min": lv["gross_min"],
            "resource_types": int(row["Types"]), "recipes": int(row["Recipes"]),
            "scarcity_index": float(row["Scarcity idx"]), "items": items,
            "new_content": contents, "customer_demands": lv["demands"],
            "goods_per_demand": lv["goods"],
            "order_sizes_frozen": frozen_order_sizes(lv["goods"], lv["demands"]),
            "demand_arrival_s": inputs["proposed"]["demands"]["arrival_s"],
            "demand_types": lv["demand_types"], "new_demand_types": lv["new_demand_types"],
            "start_state": previous, "end_state": end,
            "hand_bundles_per_min": {"wood": float(row["Hand wood b/min"]),
                                     "stone": float(row["Hand stone b/min"])},
            "truck_gather_multiplier": model.state_at(L)["truck_mult"],
            "raid": {"raiders_incl_alphas": int(raids[1]), "alphas": int(raids[2]),
                     "gate_hp": int(row["Gate HP"]), "armed_at_start": True,
                     "arms_when": "earlier earned watchtower; carry the paused-or-active raid clock",
                     "test_fixture": {"force_warning_at_s": 120, "warning_s": 300, "seed": 113000 + L}},
            "minutes": {"model": float(row["Model min"]), "p50": float(row["p50 min"]),
                        "p90": float(row["p90 min"])},
            "pacing": {"typical_day_p50": float(row["Typical day (p50)"]),
                       "typical_active_min_p50": float(row["Typical active min (p50)"]),
                       "offline_share": float(row["Offline share"]), "daily_share": float(row["Daily share"])},
            "t85_source": f"T85 rev 7 @{SOURCE_SHA} sim/economy_w1_levels.csv row {L}",
            "unlocks": material_unlocks + [e["id"] for e in contents] + named_unlocks,
            "prerequisites": [f"W1-L{L-1:02} complete", "Retain paid holdings and level-scoped receipts"],
            "ftue": False,
            "acceptance_test": {"command": "python3 Data/levels/verify_world1_l11_l50.py",
                                "level_key": f"W1-L{L:02}", "kind": "executable_data_contract"},
            "runtime_verification": {"status": "not implemented or verified by this data-only PR"},
            "exit_requires": {"prior_level_complete": f"W1-L{L-1:02}",
                              "paid_level_items": [i["id"] for i in items],
                              "fulfilled_eligible_demands": lv["demands"]},
        }
        if material_unlocks:
            level["prerequisites"].append("Reachable acquisition and producer input routes before a mandatory use: " + ", ".join(material_unlocks))
        if L == 50:
            level["exit"] = "Record the World 1 milestone once; retain the playable camp, current demands and current raids."
        apply_card(level, presentation.get(str(L), {}))
        levels.append(level)
        previous = end
    data = {
        "schema": "havenline.world_levels.v2 (PROPOSED; no loader exists in 0.10.8)",
        "status": "DRAFT | docs/data only; not wired to runtime or release",
        "source": {
            "economy": f"compass/t85-economy-2026-11-30 @{SOURCE_SHA}",
            "economy_revision": 7,
            "files_sha256": SOURCE_HASHES,
            "schema_and_join": f"PR #119 compass/l1-10-level-data-2026-11-30 @{EARLY_SHA}",
            "l01_l10_files_sha256": EARLY_HASHES,
            "combined_csv_authority": "All 34 PR119 columns for L1–10; eight extra rev7 columns retain source values; all 42 rev7 columns for L11–50 (Kaleb, 2026-12-02)",
            "generation": "Pinned Model.levels with frozen scales/pads and exact post adjustments; no recalibration",
            "repair_authority": "Preserved prior PR #118 owner-approved universal repair formula, including gates and fences",
        },
        "units": units,
        "rules": rules_from_source(inputs),
        "totals_l11_l50": {
            "levels": len(levels), "new_content": sum(len(l["new_content"]) for l in levels),
            "items": sum(len(l["items"]) for l in levels),
            "demands": sum(l["customer_demands"] for l in levels),
            "displayed_bundles": sum(l["bill_total_bundles"] for l in levels),
            "p50_sum_min": float(sum(Decimal(str(l["minutes"]["p50"])) for l in levels)),
            "sum_interpretation": "Sum of published per-level medians; calendar pacing uses the published typical-persona columns",
        },
        "personas": inputs["proposed"]["rev6"]["personas"],
        "runtime_changes": [
            "Wire level loading, level-scoped receipts and save migration before gameplay use.",
            "Apply content effects only after their final paid build step; retain ownership through recoverable outages.",
            "Implement offline production, daily goals, exact recipe reachability and current-price repairs with runtime acceptance evidence.",
        ],
        "levels": levels,
    }
    return {
        "world1_l11_l50.json": (json.dumps(data, indent=2, ensure_ascii=False) + "\n").encode(),
        "t85_rev7_w1_l01_l50.csv": combined_csv(rows),
    }


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-dir", type=Path, help="Exact source files at the pinned commit")
    parser.add_argument("--output-dir", type=Path, default=HERE)
    parser.add_argument("--check", action="store_true", help="Fail on any generated-output difference; write nothing")
    args = parser.parse_args(argv)
    try:
        outputs = generate(args.source_dir)
        failed = []
        if not args.check:
            args.output_dir.mkdir(parents=True, exist_ok=True)
        for name, data in outputs.items():
            path = args.output_dir / name
            if args.check:
                if not path.exists() or path.read_bytes() != data:
                    failed.append(name)
                    print(f"FAIL  generated output differs: {name}")
                else:
                    print(f"PASS  reproducible output: {name}")
            else:
                path.write_bytes(data)
                print(f"WROTE {name}: {len(data)} bytes")
        print("RESULT: FAIL" if failed else "RESULT: PASS")
        return int(bool(failed))
    except (OSError, ValueError, KeyError, TypeError, AssertionError) as exc:
        print(f"FAIL  regeneration: {exc}\nRESULT: FAIL")
        return 1


if __name__ == "__main__":
    sys.exit(main())
