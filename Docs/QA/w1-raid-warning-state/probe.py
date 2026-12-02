import json
from pathlib import Path
import sys

source = Path(sys.argv[1])
sys.path.insert(0, str(source))
from economy_sim import DT, Model, Run

m = Model(json.loads((source / "economy_w1.json").read_text()))
r = Run(m, 113011, deterministic=True, failed_raid_level=11)
r.level = 11
r.owned = {"cooker", "tower", "hearth"}
r.schedule_first()
r.t = r.raid_clock - DT
r.raid_clock = 2 * DT
r.tick_raids(11)
assert not r.destroyed and not r.repair_queue and not r.raids
r.t += DT
r.tick_raids(11)
assert m.c["raid_warning_s"] == 300
assert r.raids[0]["t"] - r.t == 300
assert {"cooker", "hearth", "tower"} <= r.destroyed
assert {row[0] for row in r.repair_queue} >= r.destroyed

# At the nominal warning boundary the source has already changed authoritative model state.
print(json.dumps({"boundary_s": r.t, "reported_attack_s": r.raids[0]["t"],
                  "phase_at_boundary": r.raid_phase, "destroyed": sorted(r.destroyed),
                  "queued_bills": r.repair_queue}, indent=2))
print("RESULT: PASS (timing divergence reproduced in source model)")
