#!/usr/bin/env python3
"""Read-only Lane D checks against the frozen World 1 design pack; not gameplay."""
import argparse
import hashlib
import json
from pathlib import Path

MANIFEST = "4d01c8a7b7fdfb91803b7d3010ca46dd67e2e5502ded09d9e268d593abb2688f"


def run(root):
    passed = 0

    def check(label, condition):
        nonlocal passed
        if not condition:
            raise ValueError(label)
        passed += 1
        print("PASS |", label)

    raw = (root / "data-pack/manifest.json").read_bytes()
    check("approved manifest pin", hashlib.sha256(raw).hexdigest() == MANIFEST)
    entries = {item["path"]: (item["bytes"], item["sha256"]) for item in json.loads(raw)["files"]}

    def read(path):
        raw = (root / path).read_bytes()
        check("manifest member " + path,
              entries.get(path) == (len(raw), hashlib.sha256(raw).hexdigest()))
        return json.loads(raw)

    pinned = read("tools/fixtures/input/06-repo-snapshot-main/Data/levels/world1_l01_l10.json")
    authored = read("data-pack/world1_l11_l50.patched.json")
    house = read("data-pack/storehouse.json")
    config = read("data-pack/conveyor_unlocks.json")
    truck = read("data-pack/equipment_ladders.json")["truck"]
    aliases = read("data-pack/save_aliases.json")
    rows = pinned["levels"] + authored["levels"]
    check("only World 1 scope, 50 levels in sequence",
          [(r["world_id"], r["local_level"]) for r in rows] == [("world_01", n) for n in range(1, 51)])
    check("no duplicate paid ID within a level",
          all(len({i["id"] for i in r["items"]}) == len(r["items"]) for r in rows))
    levels = {r["local_level"]: {item["id"]: item for item in r["items"]} for r in rows}

    def ordered(level, receipt_ids):
        return [name for name in levels[level] if name in receipt_ids] == receipt_ids

    check("five storehouse tiers", [x["level"] for x in house["tiers"]] == [1, 10, 20, 30, 40])
    for tier in house["tiers"]:
        level, steps = tier["level"], tier["step_ids"]
        check(f"L{level} storehouse steps in authored order", ordered(level, steps))
        if level >= 20:
            check(f"L{level} identifies terminal storehouse step",
                  tier["claim_on_final_step"] and steps[-1] == tier["id"]
                  and [levels[level][i]["step_index"] for i in steps] == [1, 2])
    check("T1/T2 theft unset; T3–5 multipliers as designed",
          [t["theft_multiplier"] for t in house["tiers"]] == ["UNSET", "UNSET", 0.6, 0.4, 0.25])
    check("L1 retains three native receipts and no title consolidation",
          aliases["l1_storehouse_steps_keep_identity"] == house["tiers"][0]["step_ids"]
          and house["tiers"][0]["l1_fold"].startswith("UNAPPLIED"))
    check("L5/L10 sidecar aliases stay held",
          set(aliases["pinned_sidecar_candidates_disabled"]) == {"w1_l05", "w1_l10"}
          and aliases["identity"] == ["world_id", "local_level", "item_id"])
    cap = house["offline_cap"]
    vault = cap["source_vault"]
    check("L21 final vault is distinct from storehouse tier",
          (cap["earliest_level"], cap["base_h"], cap["owned_final_vault_h"]) == (11, 8, 12)
          and cap["no_tier_grants_cap"] and cap["stock_not_lost_at_cap"]
          and vault["level"] == 21 and vault["claim_on_final_step"]
          and vault["step_ids"] == ["storehouse_upgrade_step1", "storehouse_upgrade"]
          and ordered(21, vault["step_ids"]))
    check("L5 apron stub grants no functioning belt",
          house["addons"][0]["status"] == "UNAPPLIED"
          and house["addons"][0]["unlock_conveyor"] is None and "storehouse_addon_a" not in levels[5])

    joins = [(7, "meal_conveyor", "meal_conveyor"), (9, "supply_conveyors", "supply_conveyors"),
             (15, "return_belts", "storehouse_addon_b"), (25, "food_dock", "storehouse_addon_c"),
             (35, "industrial_belts", "storehouse_addon_d"), (45, "staged_orders", "storehouse_addon_e")]
    check("six exact conveyor receipt joins",
          [(r["level"], r["id"], r["producer_receipt"]) for r in config["connections"]] == joins)
    for level, name, item in joins:
        check(f"L{level} {name} joins same-level paid ID", item in levels[level])
    check("L45 staging is distinct from L46 contracts",
          "contract_board" not in levels[45] and ordered(46, ["contract_board_step1", "contract_board_step2", "contract_board"]))
    check("L23 caravan post distinguishes all three steps",
          ordered(23, ["caravan_post_step1", "caravan_post_step2", "caravan_post"]))

    ports = house["ports"]
    check("storehouse and conveyor port contracts match", ports == config["ports"])
    check("LEFT input, FRONT-LEFT output, RIGHT fuel isolated",
          (ports["receiving"]["face"], ports["dispatch"]["face"], ports["fuel"]["face"])
          == ("LEFT", "FRONT-LEFT", "RIGHT") and ports["fuel"]["isolated_from_public_stock_queue"])
    check("rear solid even with render vent; no truck shortcut",
          ports["rear"] == {"solid": True, "opening": False, "vent_is_not_a_port": True}
          and ports["direct_truck_unload"] is False)
    check("left-only T5 hoist, never crosses public aisle",
          ports["hoist"] == {"available_at_tier": 5, "zone": "LEFT only; never travels over the public aisle"})
    check("door, public aisle, interaction gap are distinct values",
          (ports["front_door_clear_m"], ports["public_lane_clear_m"], ports["approved_belt_gap_m"]) == (2.12, 1.4, 1.026))
    check("no guessed runtime coordinates or orientations",
          ports["coordinates"] == "UNSET" and all(r["orientation"] == "UNSET" for r in config["connections"]))
    for level, name, materials in [(11, "smokehouse_step1", ["coal", "fuel"]),
                                    (21, "storehouse_upgrade_step1", ["slate", "metal"])]:
        check(f"L{level} first stage requires 1 of each new resource",
              all(levels[level][name]["bill"].get(m) == 1 for m in materials))
    for level, station, prohibited in [(31, "smelter", {"steel", "rubber"}), (41, "frame_workbench", {"frame"})]:
        ids = [station + "_step1", station + "_step2", station]
        check(f"L{level} initial station is not self-funded by its output",
              ordered(level, ids) and all(not prohibited.intersection(levels[level][i]["bill"]) for i in ids))
    check("five distinct 8-wood recruitment scopes, separate from L1 rescue",
          [n for n, items in levels.items() if "survivor_recruit" in items] == [6, 14, 22, 30, 38]
          and all(levels[n]["survivor_recruit"]["bill"] == {"wood": 8} for n in [6, 14, 22, 30, 38])
          and "survivor_plot" in levels[1])
    order = ["snow_garage", "snow_truck"]
    check("L27 is first new garage/truck purchase, separate ordered IDs and exact bills",
          all(not set(order).intersection(levels[n]) for n in range(1, 27))
          and ordered(27, order) and truck["purchase_order"] == order
          and [levels[27][i]["bill"] for i in order] == [i["resource_bill"] for i in truck["receipts"]]
          == [{"wood": 30, "stone": 20, "planks": 12, "blocks": 8},
              {"metal": 32, "fuel": 24, "rubber": 24, "coal": 12}])
    check("legacy paid vehicle and calendar entitlement stay separate",
          truck["legacy_owned_keep"] and truck["calendar_candidate_is_separate"]
          and truck["no_advance_from_cosmetic_entitlement"])
    if "snow_garage" not in (levels[27]["snow_truck"].get("requires_paid_item_ids") or []):
        print("HOLD | L27 truck lacks a typed garage edge in this item row. Array order is not authorization.")
    print("NOT RUN | On-foot/material routes, orders, live authorization, mesh/collider clearance, camera, devices.")
    print(f"RESULT: PASS ({passed} Lane D design checks, not gameplay)")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("unpacked_root", type=Path)
    try:
        run(parser.parse_args().unpacked_root)
    except (OSError, ValueError, TypeError, KeyError) as error:
        raise SystemExit(f"RESULT: FAIL | {error}") from error
