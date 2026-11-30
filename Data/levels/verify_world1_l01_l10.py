"""Check world1_l01_l10.json against T85 rev 3's per-level CSV. Python 3 stdlib only.

Usage (repo root):
  git show 959c1c4296f83838fb7d6e2beb3a12328c3b3c58:sim/economy_w1_levels.csv > /tmp/t85.csv
  python3 Data/levels/verify_world1_l01_l10.py /tmp/t85.csv
Prints one PASS/FAIL line per level and RESULT: PASS|FAIL; exit 1 on any mismatch.
"""
import csv, json, sys
from pathlib import Path

KINDS = ("wood", "stone", "meat", "planks", "blocks", "coal", "fuel", "slate", "metal", "steel", "frame")

def main(csv_path):
    data = json.loads(Path(__file__).with_name("world1_l01_l10.json").read_text())
    rows = {int(r["Level"]): r for r in csv.DictReader(open(csv_path, newline=""))}
    bad = 0
    levels = data["levels"]
    if [l["local_level"] for l in levels] != list(range(1, 11)):
        print("FAIL  levels are not exactly 1..10"); bad += 1
    for l in levels:
        r, errs = rows[l["local_level"]], []
        for k in KINDS:
            want = int(r[f"Bill {k} (b)"])
            if l["bill_bundles"].get(k, 0) != want: errs.append(f"{k} {l['bill_bundles'].get(k, 0)}!={want}")
        if sum(sum(i["bill"].values()) for i in l["items"]) != int(r["Bill total (b)"]): errs.append("items do not sum to bill total")
        if l["minutes"]["model"] != float(r["Model min"]): errs.append("model minutes")
        if f"{l['raid']['raiders_incl_alphas']}w/{l['raid']['alphas']}a" != r["Raid size (w/a)"]: errs.append("raid size")
        if l["raid"]["gate_hp"] != int(r["Gate HP"]): errs.append("gate hp")
        if l["customer_demands"] != int(r["Demands"]) or l["goods_per_demand"] != int(r["Goods per demand"]): errs.append("demands")
        if l["local_level"] <= 3 and any(l["bill_bundles"].get(k) for k in ("planks", "blocks")): errs.append("planks/blocks before L4")
        print(("FAIL  " if errs else "PASS  ") + l["level_key"] + ("  " + "; ".join(errs) if errs else ""))
        bad += bool(errs)
    if any(k in json.dumps(data).lower() for k in ("price_usd", "gem", "iap")):
        print("FAIL  pledge: purchase field in level data"); bad += 1
    print("RESULT: " + ("FAIL" if bad else "PASS"))
    return 1 if bad else 0

if __name__ == "__main__":
    sys.exit(main(sys.argv[1]))
