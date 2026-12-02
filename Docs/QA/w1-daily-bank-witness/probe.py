#!/usr/bin/env python3
"""Source QA: compare the declared missed-day bank to the T85 simulator API."""
import hashlib
import importlib.util
import json
import pathlib
import sys

sim, rules_json = [pathlib.Path(arg) for arg in sys.argv[1:]]
data = sim.with_name("economy_w1.json")
spec = importlib.util.spec_from_file_location("t85", sim)
t85 = importlib.util.module_from_spec(spec)
spec.loader.exec_module(t85)
rules = json.loads(rules_json.read_text())["rules"]["daily_goals"]
m = t85.Model(t85.load(data, []))
personas = m.r6["personas"]
checks = {}
def check(name, passed):
    checks[name] = bool(passed)
    assert passed, name

n = rules["goals_per_day"]
seconds = rules["reward_hands_on_min"] * 60
limit = rules["bank_goals"]
check("authored cap and optional start", (rules["from_level"], n, seconds, rules["bank_days"], limit, rules["required_for_progression"]) == (11, 3, 300, 3, 9, False))

def trace(level, key):
    r = t85.Run(m, 8501, deterministic=True, persona=personas[key])
    r.level = level
    out = [{"day": r.day, "bank": r.daily_bank, "pending_seconds": r.daily_pending}]
    for _ in range(4 * len(r.persona["sessions"])):
        r.go_away()
        out.append({"day": r.day, "bank": r.daily_bank, "pending_seconds": r.daily_pending})
    return out

l10 = trace(10, "typical")
l11 = trace(11, "typical")
skip = trace(11, "typical_no_dailies")
check("L10 never credits daily rewards", all(row["pending_seconds"] == 0 for row in l10))
check("second same-day session does not add daily credit", l11[1]["day"] == 0 and l11[1]["pending_seconds"] == 0 and l11[3]["pending_seconds"] == n * seconds)
check("no-dailies persona earns no credit", all(row["pending_seconds"] == 0 for row in skip))
check("three days yield 45 minutes in pending credit, not a claimable bank", l11[6] == {"day": 3, "bank": 0, "pending_seconds": limit * seconds})
check("four rollover stress advances exceed nine-goal equivalent in pending credit", l11[-1]["bank"] == 0 and l11[-1]["pending_seconds"] == 4 * n * seconds > limit * seconds)
check("bank field is only initialized in the simulator", sim.read_text().count("self.daily_bank") == 1)

print(json.dumps({
    "scope": "pinned simulator session-boundary API, not a gameplay exploit or live claim test",
    "inputs": {p.name: hashlib.sha256(p.read_bytes()).hexdigest() for p in (sim, data, rules_json)},
    "passed": sum(checks.values()), "checks": checks,
    "l10": l10, "l11": l11, "l11_skip": skip,
}, indent=2))
