"""Check world1_l01_l10.json against the T85 per-level rows, plus the rev 4 guards. Python 3 stdlib only.

Usage (repo root):
  python3 Data/levels/verify_world1_l01_l10.py                       # rows in Data/levels/t85_rev4_1_w1_l01_l10.csv
  python3 Data/levels/verify_world1_l01_l10.py /tmp/t85.csv          # any T85 sim/economy_w1_levels.csv (e.g. a later rev)
The default CSV is T85 rev 5.1 @d9dbd043 (sim/economy_w1_levels.csv rows, L1-L3 from the rev 4.1 retune: watchtower +
quarry_drill move to L2, expansion_2 stays in L1), with the L10 item list from T85 rev 7 @8f9149b7e (fuel depot and cargo apron; garage and truck at L27).
Prints one PASS/FAIL line per level, one per guard, and RESULT: PASS|FAIL; exit 1 on any failure.
"""
import csv, json, sys
from pathlib import Path

HERE = Path(__file__).parent
KINDS = ("wood", "stone", "meat", "planks", "blocks", "coal", "fuel", "slate", "metal", "steel", "frame")
PETS = ("owl", "pet", "companion", "dog", "cat")
TRUCK = ("snow_truck", "snow_garage")

def main(csv_path):
    data = json.loads((HERE / "world1_l01_l10.json").read_text())
    rows = {int(r["Level"]): r for r in csv.DictReader(open(csv_path, newline=""))}
    bad = 0
    levels = data["levels"]
    if [l["local_level"] for l in levels] != list(range(1, 11)):
        print("FAIL  levels are not exactly 1..10"); bad += 1
    for l in levels:
        L, r, errs = l["local_level"], rows[l["local_level"]], []
        for k in KINDS:
            want = int(r[f"Bill {k} (b)"])
            if l["bill_bundles"].get(k, 0) != want: errs.append(f"{k} {l['bill_bundles'].get(k, 0)}!={want}")
        total = sum(sum(i["bill"].values()) for i in l["items"])
        if total != int(r["Bill total (b)"]) or l["bill_total_bundles"] != total: errs.append("items/bill_total do not match the CSV total")
        if abs(l["wood_eq_bundles"] - float(r["Wood-eq (b)"])) > 0.05: errs.append("wood-eq")
        if l["minutes"]["model"] != float(r["Model min"]) or l["minutes"]["p50"] != float(r["p50 min"]): errs.append("minutes")
        if abs(l["minutes"]["max_allowed"] - round(2 * l["minutes"]["model"], 1)) > 1e-9: errs.append("max_allowed != 2x model")
        if f"{l['raid']['raiders_incl_alphas']}w/{l['raid']['alphas']}a" != r["Raid size (w/a)"]: errs.append("raid size")
        if l["raid"]["gate_hp"] != int(r["Gate HP"]): errs.append("gate hp")
        if l["customer_demands"] != int(r["Demands"]) or abs(l["goods_per_demand"] - float(r["Goods per demand"])) > 1e-9: errs.append("demands")
        sizes = l["order_sizes_frozen"]
        if len(sizes) != l["customer_demands"] or abs(sum(sizes) / len(sizes) - (1 + (L - 1) / 11)) > 0.5 / len(sizes) + 1e-9: errs.append("order_sizes_frozen")
        if L <= 3 and any(l["bill_bundles"].get(k) for k in ("planks", "blocks")): errs.append("planks/blocks before L4")
        print(("FAIL  " if errs else "PASS  ") + l["level_key"] + ("  " + "; ".join(errs) if errs else ""))
        bad += bool(errs)

    def guard(name, ok, detail=""):
        nonlocal bad
        print(("PASS  " if ok else "FAIL  ") + name + ("" if ok else "  " + detail))
        bad += not ok
    for key, label in (("bill_total_bundles", "bill"), ("wood_eq_bundles", "wood-eq")):
        seq = [l[key] for l in levels]
        guard(f"G-rise {label} strictly rises L1->L10", all(b > a for a, b in zip(seq, seq[1:])), str(seq))
    for key in ("p50", "model"):
        seq = [l["minutes"][key] for l in levels]
        guard(f"G-rise minutes ({key}) strictly rise L1->L10", all(b > a for a, b in zip(seq, seq[1:])), str(seq))
    raw = [sum(sum(i["bill"].values()) for i in l["items"] if "_project_" in i["id"]) for l in levels]
    guard("G-M2 raw project bundles strictly rise L3->L10 (one-off unlocks excluded)", all(b > a for a, b in zip(raw[2:], raw[3:])), str(raw[2:]))
    tot = data.get("totals_l1_l10", {})
    want_min, want_bill = round(sum(l["minutes"]["model"] for l in levels), 1), sum(l["bill_total_bundles"] for l in levels)
    guard("G-totals totals_l1_l10 equal the sum of the level rows", tot.get("model_minutes") == want_min and tot.get("bill_bundles") == want_bill,
          f"stated {tot} vs rows model_minutes={want_min}, bill_bundles={want_bill}")
    pet_hits = [(l["level_key"], i["id"]) for l in levels for i in l["items"]
                if any(p in (i["id"] + " " + i["title"]).lower() for p in PETS)]
    guard("G-pet no pet in any bill", not pet_hits, str(pet_hits))
    req = levels[0].get("exit_requires", {})
    req_text = json.dumps(req).lower()
    guard("G-owl no owl/pet in the L1 exit", bool(req) and not any(p in req_text for p in PETS), req_text)
    # T85 rev 7 (Kaleb Dec 2): the garage and truck unlock at campaign level 27, so neither is in any L1-L10 bill,
    # no L1-L10 level unlocks them or ends with a truck, and rules.truck_first_level is 27.
    early = [(l["level_key"], i["id"]) for l in levels for i in l["items"] if i["id"] in TRUCK]
    early += [(l["level_key"], "unlocks") for l in levels if set(l.get("unlocks", [])) & set(TRUCK)]
    early += [(l["level_key"], "end_state.truck") for l in levels if l.get("end_state", {}).get("truck")]
    first = data.get("rules", {}).get("truck_first_level")
    guard("G-truck garage/truck not in L1-L10 (unlock at L27, T85 rev 7)", not early and first == 27, f"{early} truck_first_level={first}")
    guard("G-units every bill kind has a stated unit", all(k in data["units"] for l in levels for k in l["bill_bundles"]))
    if any(k in json.dumps(data).lower() for k in ("price_usd", "\"gem", "iap", "loot_box", "gacha")):
        print("FAIL  pledge: purchase field in level data"); bad += 1
    print("RESULT: " + ("FAIL" if bad else "PASS"))
    return 1 if bad else 0

if __name__ == "__main__":
    sys.exit(main(sys.argv[1] if len(sys.argv) > 1 else HERE / "t85_rev4_1_w1_l01_l10.csv"))
