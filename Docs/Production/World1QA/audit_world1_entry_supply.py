#!/usr/bin/env python3
"""Inventory first-billed goods in pinned W1 data. This is not a runtime verifier."""
import argparse
import hashlib
import json
from pathlib import Path

def analyze(directory):
    files = [directory / name for name in ("world1_l01_l10.json", "world1_l11_l50.json")]
    payloads = [file.read_bytes() for file in files]
    rows = [level for payload in payloads for level in json.loads(payload)["levels"]]
    if [row["local_level"] for row in rows] != list(range(1, 51)):
        raise ValueError("Expected the joined World 1 levels in order, once each")
    first = {}
    for row in rows:
        for kind, amount in row["bill_bundles"].items():
            if amount > 0:
                first.setdefault(kind, row["local_level"])
    cases = []
    for index in sorted(set(first.values()) - {1}):
        row = rows[index - 1]
        goods = sorted(kind for kind, level in first.items() if level == index)
        totals = {kind: row["bill_bundles"][kind] for kind in goods}
        offers = [
            {"id": item["id"], "first_goods": {kind: item["bill"][kind] for kind in goods if item["bill"].get(kind, 0) > 0}}
            for item in row["items"]
            if any(item["bill"].get(kind, 0) > 0 for kind in goods)
        ]
        recomputed = {kind: sum(item["first_goods"].get(kind, 0) for item in offers) for kind in goods}
        if recomputed != totals:
            raise ValueError(f"Offer totals disagree at {row['level_key']}: {recomputed} != {totals}")
        cases.append({"entry": row["level_key"], "first_billed_totals": totals,
                      "affected_offers": offers, "new_goods_also_listed_as_unlocks": sorted(set(goods) & set(row["unlocks"])),
                      "required_runtime_witness": "Start from a valid prior completion with zero of these goods; show their reachable source or entire usable production chain before any mandatory bill/request that needs them."})
    return {"data_sha256": {f.name: hashlib.sha256(p).hexdigest() for f, p in zip(files, payloads)}, "rows": len(rows), "entry_cases": cases, "runtime_coverage_claimed": False}

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path, help="Data/levels from the exact draft revision")
    args = parser.parse_args()
    print(json.dumps(analyze(args.directory), indent=2))
