"""World 1 data-only seam check. Does not modify either input or run Godot."""
import argparse
import json
from pathlib import Path

AXE_TIERS = {"orbit_upgrade": (1, 3), "orbit_upgrade_5": (3, 5),
             "orbit_upgrade_7": (5, 7), "orbit_upgrade_9": (7, 9)}
REPAIR_PREFIX = "ceil(0.35 x level price x missing_hp/max_hp)"


def findings(early, late):
    errors = []
    for doc, start, end in ((early, 1, 10), (late, 11, 50)):
        levels = doc["levels"]
        if [row["local_level"] for row in levels] != list(range(start, end + 1)):
            return [f"L{start}–{end}: unexpected level coverage"]
        rules = doc["rules"]
        wording = rules.get("repair", "")
        if ("repair_free_max_missing_fraction" in rules
                or not wording.startswith(REPAIR_PREFIX)
                or "every repair costs" not in wording):
            errors.append(f"L{start}–{end}: repair policy must charge for all damage")
    if early["rules"].get("repair") != late["rules"].get("repair"):
        errors.append("joined repair policy differs")
    levels = early["levels"] + late["levels"]
    sold = {}
    for level, row in enumerate(levels, 1):
        before, after = row["start_state"], row["end_state"]
        if level > 1:
            prev = levels[level - 2]["end_state"]
            for key in sorted(prev.keys() | before.keys()):
                if key not in prev or key not in before or prev[key] != before[key]:
                    errors.append(f"L{level-1}→L{level}: state differs for {key}")
        offers = [item for item in row["items"] if item["id"] in AXE_TIERS]
        if not offers:
            if before["axes"] != after["axes"]:
                errors.append(f"L{level}: no axe offer accounts for the change")
            continue
        if len(offers) != 1:
            errors.append(f"L{level}: expected one axe purchase, found {len(offers)}")
        for item in offers:
            name = item["id"]
            if name in sold:
                errors.append(f"L{level}: {name} already billed at L{sold[name]}")
            sold[name] = level
            left, right = AXE_TIERS[name]
            if (before["axes"], after["axes"]) != (left, right):
                errors.append(f"L{level}: {name} must advance {left}→{right}")
            bill = item.get("bill")
            if not isinstance(bill, dict) or not bill or any(type(v) is not int or v <= 0 for v in bill.values()):
                errors.append(f"L{level}: {name} must have a positive integer bill")
            if name not in row["unlocks"]:
                errors.append(f"L{level}: {name} missing from unlocks")
    if set(sold) != AXE_TIERS.keys():
        errors.append("one or more required axe offers are missing")
    return errors


def read(root):
    return [json.loads((root / f"Data/levels/world1_{name}.json").read_text())
            for name in ("l01_l10", "l11_l50")]


def main():
    p = argparse.ArgumentParser()
    p.add_argument("checkout", type=Path, help="checked-out custom branch or pinned commit")
    args = p.parse_args()
    errors = findings(*read(args.checkout))
    for failure in errors:
        print("FAIL:", failure)
    print("RESULT:", "FAIL" if errors else "PASS")
    return bool(errors)


if __name__ == "__main__":
    raise SystemExit(main())
