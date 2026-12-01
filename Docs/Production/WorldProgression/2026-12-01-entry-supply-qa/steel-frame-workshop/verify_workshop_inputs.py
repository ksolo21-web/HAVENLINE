#!/usr/bin/env python3
"""Draft World 1 steel/frame material-accounting witness, not an engine verifier."""
from collections import Counter
from hashlib import sha256
from pathlib import Path
import argparse
import json

LEVEL_SHA = "7f1f6f7a4d9fa0104ebcb32f9690605e0be5bb8fddfee9ecfe45f5450e7a1787"
ECONOMY_SHA = "f5bbf01a638305424fc28edeb2acc6865fddbb5e1a7c7d81a469f82525457ef2"
PRODUCTS = ("steel", "frame")

def require(ok, message):
    if not ok:
        raise ValueError(message)

def read_exact(path, digest):
    content = Path(path).read_bytes()
    require(sha256(content).hexdigest() == digest, f"unexpected bytes at {path}")
    return json.loads(content)

def batches(bill):
    return {"steel": bill["steel"]+bill["frame"], "frame": bill["frame"]}

def opening_stock(bill, recipes):
    """Strict lower bound: pay direct bill + smelt/assemble, not making other stock."""
    counts = batches(bill)
    stock = Counter({k:v for k,v in bill.items() if k not in PRODUCTS and v})
    for product in PRODUCTS:
        for key, count in recipes[product].items():
            if key not in PRODUCTS:
                stock[key] += count * counts[product]
    return stock

def apply(stock, bill):
    require(all(stock[k] >= n for k, n in bill.items()), "insufficient typed inputs")
    stock.subtract(bill)

def exercise(row, recipes, initial):
    remaining = initial.copy()
    bill = row["bill_bundles"]
    for kind in PRODUCTS:
        for _ in range(batches(bill)[kind]):
            apply(remaining, recipes[kind])
            remaining[kind] += 1
    seen = set()
    for order in row["items"]:
        require(order["id"] not in seen, "duplicate item within a level")
        seen.add(order["id"])
        apply(remaining, order["bill"])
    require(not any(remaining.values()), f"residual balance {remaining}")

def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("levels")
    cli.add_argument("economy")
    args = cli.parse_args()
    levels = read_exact(args.levels, LEVEL_SHA)["levels"]
    spec = read_exact(args.economy, ECONOMY_SHA)
    recipes = {kind: spec["proposed"]["recipes"][kind]["inputs"] for kind in PRODUCTS}
    require(recipes == {"steel":{"metal":2,"coal":1}, "frame":{"steel":1,"planks":2,"blocks":1}},
            "recipe contract differs")
    by_level = {r["local_level"]:r for r in levels}
    require(len(by_level)==len(levels) and set(by_level)==set(range(11,51)), "draft range")
    for kind, first_level in (("steel",31),("frame",41)):
        require(min(level for level,row in by_level.items() if row["bill_bundles"][kind]>0)==first_level, "first bill tier")
        first = by_level[first_level]
        require(all(item["bill"].get(kind,0)>0 for item in first["items"]), "an independent exit work order exists; recalculate sequence")
        print(f"FIRST BILL {kind} L{first_level}; all {len(first['items'])} paid work orders need it")
    positives = 0
    negatives = 0
    for level in range(31,51):
        row = by_level[level]
        bill = row["bill_bundles"]
        exact = opening_stock(bill,recipes)
        exercise(row,recipes,exact)
        positives += 1
        for key in ("metal","coal","planks","blocks"):
            short = exact.copy()
            short[key] -= 1
            try:
                exercise(row,recipes,short)
            except ValueError as error:
                require(str(error)=="insufficient typed inputs", f"unexpected failure {error}")
                negatives += 1
            else:
                raise ValueError(f"L{level} accepted one-unit-short {key} stock")
        focus = {key:exact[key] for key in ("metal","coal","planks","blocks")}
        print(f"L{level} production={batches(bill)} direct={ {k:bill[k] for k in focus} } exact={focus}")
    print(f"RESULT: PASS ({positives} exact settlements, {negatives} one-unit-short rejections)")
    print("Scope: data-only arithmetic, no actual workshops, reservations, level load, fuel production, tool upgrade or timing tested.")

if __name__ == "__main__":
    main()
