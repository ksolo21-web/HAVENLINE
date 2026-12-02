#!/usr/bin/env python3
"""Build exact-input acceptance fixtures; never modify level rows or save files."""
import copy
import hashlib
import json
import sys
from pathlib import Path

root = Path(sys.argv[1])
directory = root / "Data/levels"
early = directory / "world1_l01_l10.json"
late = directory / "world1_l11_l50.json"
l1, l2 = map(lambda p: json.loads(p.read_text()), (early, late))
assert hashlib.sha256(early.read_bytes()).hexdigest() == l2["source"]["l01_l10_files_sha256"]["Data/levels/world1_l01_l10.json"]
levels = l1["levels"] + l2["levels"]
item = "survivor_recruit"
entries = []
for row in levels:
    offers = [x for x in row["items"] if x["id"] == item]
    if not offers:
        continue
    assert len(offers) == 1 and offers[0]["bill"] == {"wood": 8}
    assert row["end_state"]["survivors"] == row["start_state"]["survivors"] + 1
    if "exit_requires" in row:
        assert item in row["exit_requires"]["paid_level_items"]
    else:
        assert row["local_level"] == 6 and row["goal"] == "A second survivor joins the crew"
    entries.append({"key": [row["world_id"], row["local_level"], item],
                    "start":row["start_state"]["survivors"],"end":row["end_state"]["survivors"],
                    "wood":offers[0]["bill"]["wood"]})
assert [e["key"][1] for e in entries] == [6,14,22,30,38]
assert [(e["start"],e["end"]) for e in entries] == [(n,n+1) for n in range(1,6)]

initial = {"wood":16,"house_cash":0,"progress_receipts":[],"workers":{"original":{"alive":False,"cash":3}}}
replacement = copy.deepcopy(initial)
replacement["wood"] -= entries[0]["wood"]
replacement["workers"]["original"]["alive"] = True
recruit = copy.deepcopy(initial)
recruit["wood"] -= entries[0]["wood"]
recruit["progress_receipts"].append(entries[0]["key"])
recruit["workers"]["new"] = {"alive":True,"cash":0,"pack":{}}
recovered = copy.deepcopy(recruit)
recovered["wood"] -= entries[0]["wood"]
recovered["workers"]["original"]["alive"] = True
banked = copy.deepcopy(recovered)
banked["workers"]["original"]["cash"] = 0
banked["house_cash"] = 3

def invariant(state):
    return state["house_cash"] + sum(w["cash"] for w in state["workers"].values()) == 3

assert all(invariant(state) for state in [initial,replacement,recruit,recovered,banked])
assert entries[0]["key"] not in replacement["progress_receipts"]
assert entries[1]["key"] not in recruit["progress_receipts"]
assert recruit["workers"]["original"] == initial["workers"]["original"]
assert recruit["workers"]["new"]["cash"] == 0
assert recovered["wood"] == banked["wood"] == 0
cases = [
    {"case":"L6 replacement only","initial":initial,"expected_after":replacement,
     "must_still_need":entries[0]["key"],"cold_reopen":True},
    {"case":"L6 scheduled recruit only","initial":initial,"expected_after":recruit,
     "preserve_fallen_original":True,"cold_reopen":True},
    {"case":"replace original after L6 recruit","initial":recruit,"expected_after":recovered,
     "keep_second_slot":True,"cold_reopen":True},
    {"case":"original banks its three coins, then retry","initial":recovered,"expected_after":banked,
     "repeat_expected_after":banked,"cold_reopen":True},
    {"case":"L14 has its own purchase identity","existing_receipts":[entries[0]["key"]],
     "must_still_need":entries[1]["key"],"wood_cost":8,"cold_reopen":True},
]
print(json.dumps({"status":"source verification passed; runtime acceptance not executed",
                   "late_source_sha256":hashlib.sha256(late.read_bytes()).hexdigest(),
                   "data":entries,"cases":cases},indent=2))
