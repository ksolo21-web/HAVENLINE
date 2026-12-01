#!/usr/bin/env python3
"""Fail if the staged run is missing, loses material, or cannot cold reload."""
import json
import sys
from pathlib import Path

run_dir = Path(sys.argv[1])
def load(size, stage, exact_checks):
    rows = [line.removeprefix("T11_BASIC_PLACEMENT ")
            for line in (run_dir / f"{size}-{stage}.log").read_text().splitlines()
            if line.startswith("T11_BASIC_PLACEMENT ")]
    assert len(rows) == 1, (size, stage, len(rows))
    doc = json.loads(rows[0])
    assert len(doc["checks"]) == exact_checks and all(doc["checks"].values()), doc["checks"]
    return doc

for size in (64, 65, 128):
    a = load(size, "write", 7)
    b = load(size, "read", 2)
    x, y = a["checkpoint"], b["checkpoint"]
    assert a["pid"] != b["pid"] and x == y and sum(x["units"].values()) == size
    assert len(x["arrivals"]) == len({event["sequence"] for event in x["arrivals"]})
    for kind, quantity in x["units"].items():
        assert sum(e["units"] for e in x["arrivals"] if e["kind"] == kind) == quantity
    print(f"{size} items | {len(x['arrivals'])} landing events | {x['peak_concurrent_flights']:g} peak concurrent"
          f" | {x['elapsed_depart_to_finish_s']:.3f}s outbound-to-last | {x['elapsed_first_to_last_s']:.3f}s first-to-last"
          f" | {x['elapsed_input_to_first_s']:.3f}s walk-start-to-first")
