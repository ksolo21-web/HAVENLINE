"""Compare the pinned reference economy's unpaid recruit income to the joined roster."""
import json
import math
import sys
from pathlib import Path

source, data = map(Path, sys.argv[1:])
sys.path.insert(0, str(source))
from economy_sim import DT, Model, Run

m = Model(json.loads((source / "economy_w1.json").read_text()))
rows = {row["local_level"]: row for row in json.loads(data.read_text())["levels"]}
out = {}
for level in (14, 22, 30, 38):
    row = rows[level]
    start = row["start_state"]["survivors"]
    end = row["end_state"]["survivors"]
    payment = next(i["bill"] for i in row["items"] if i["id"] == "survivor_recruit")
    assert payment == {"wood": 8} and end == start + 1
    state = m.state_at(level)
    assert state["survivors"] == end
    r = Run(m, 113014, deterministic=True)
    r.level = level
    assert "survivor_recruit" not in r.built
    r.passive(state)
    authorized_start_roster = Run(m, 113014, deterministic=True)
    authorized_start_roster.level = level
    authorized_start_roster.passive({**state, "survivors": start})
    excess = {
        k: (r.stock[k] - authorized_start_roster.stock[k]) * 3600 / DT
        for k in ("wood", "stone", "meat")
    }
    assert math.isclose(sum(excess.values()), m.p["survivor_passive_bpm"] * 60)
    assert all(v > 0 for v in excess.values())
    out[level] = {"joined_start": start, "joined_after_recruit": end, "recruit_bill": payment,
                  "model_workers_before_payment": state["survivors"],
                  "extra_per_active_hour_at_that_rate": {k: round(v, 6) for k, v in excess.items()}}
print(json.dumps(out, indent=2))
print("RESULT: PASS (the unpaid recruit's modeled income was reproduced in four levels)")
