import argparse
from copy import deepcopy
from pathlib import Path
from guard import findings, read

parser = argparse.ArgumentParser()
parser.add_argument("current", type=Path)
parser.add_argument("previous", type=Path)
args = parser.parse_args()

clean = read(args.current)
baseline = findings(*clean)
assert not baseline, baseline
old = findings(*read(args.previous))
assert "L3→L4: state differs for axes" in old
assert "L7→L8: state differs for axes" in old
assert "L1–10: repair policy must charge for all damage" in old
assert "L11–50: repair policy must charge for all damage" in old
print("PASS: current draft and previous real revision negative control")

cases = [
    ("start-owned axe", lambda a,b: a["levels"][3]["start_state"].update(axes=5),
        "L4: orbit_upgrade_5 must advance 3→5"),
    ("repeat axe", lambda a,b: b["levels"][2]["items"].append(deepcopy(
         next(i for i in a["levels"][3]["items"] if i["id"]=="orbit_upgrade_5"))),
        "L13: orbit_upgrade_5 already billed at L4"),
    ("unfunded axe", lambda a,b: next(i for i in a["levels"][7]["items"]
         if i["id"]=="orbit_upgrade_7").update(bill={}),
        "L8: orbit_upgrade_7 must have a positive integer bill"),
    ("obsolete late repair exception", lambda a,b: b["rules"].update(repair_free_max_missing_fraction=.1),
        "L11–50: repair policy must charge for all damage"),
    ("lost truck across seam", lambda a,b: b["levels"][0]["start_state"].update(truck=False),
        "L10→L11: state differs for truck"),
]
for name, mutate, expected in cases:
    a, b = deepcopy(clean)
    mutate(a, b)
    errors = findings(a, b)
    assert expected in errors, (name, errors)
    print("PASS: catches", name)
print("RESULT: PASS (7 checks)")
