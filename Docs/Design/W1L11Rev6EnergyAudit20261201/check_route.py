import json
import sys
from collections import Counter
from pathlib import Path

prefix = "T11_BASIC_PLACEMENT "
write, cold = [
    json.loads(line.removeprefix(prefix))
    for line in Path(sys.argv[1]).read_text().splitlines()
    if line.startswith(prefix)
]
assert write["pid"] != cold["pid"]
assert all(write["checks"].values()) and all(cold["checks"].values())
r, s = write["checkpoint"], cold["checkpoint"]
assert r["coal"] == s["coal"] == 27 and r["fuel"] == s["fuel"] == 18
assert len(set(r["coal_ids"])) == 27 and len(set(r["crude_ids"])) == len(set(r["fuel_ids"])) == 18
assert len(set(x["bank"] for x in r["coal_leg"]["trips"])) == 3
event_order = ("extract_crude_oil", "drop_crude_oil", "deposit_crude_oil", "refine_fuel")
event_ids = [x["event"] for x in r["events"]]
assert event_ids == list(event_order) * 18
assert all(a["t"] <= b["t"] for a, b in zip(r["events"], r["events"][1:]))
assert 0 < r["refill_wait_seconds"] <= 91
print(json.dumps({"checks": len(write["checks"]) + len(cold["checks"]),
                  "coal": r["coal"], "fuel": r["fuel"],
                  "event_counts": Counter(event_ids), "processes": 2,
                  "played_refill_wait_seconds": r["refill_wait_seconds"],
                  "coal_route_played_seconds": sum(x["seconds"] for x in r["coal_leg"]["trips"]),
                  "oil_route_played_seconds": r["route_and_refine_seconds"]}, indent=2))
