#!/usr/bin/env python3
"""Read-only trace of pinned T85 and exact PR #118; no authored files edited."""
import hashlib
import importlib.util
import inspect
import json
import sys
import textwrap
from pathlib import Path

pinned, pr = map(Path, sys.argv[1:3])
draft = json.loads((pr / "Data/levels/world1_l11_l50.json").read_text())
for path, sha in draft["source"]["files_sha256"].items():
    assert hashlib.sha256((pinned / path).read_bytes()).hexdigest() == sha, path

source = pinned / "sim/economy_sim.py"
spec = importlib.util.spec_from_file_location("t85", source)
t85 = importlib.util.module_from_spec(spec)
spec.loader.exec_module(t85)
model = t85.Model(json.loads((pinned / "sim/economy_w1.json").read_text()))
rows = {l["local_level"]: l for l in draft["levels"]}
assert rows[14]["new_content"][0]["step_ids"] == ["customer_lane_2_step1", "customer_lane_2_step2", "customer_lane_2"]
base = model.p["demands"]["arrival_s"]
mult = model.r6["lane_arrival_mult"]
cap = model.c["counter_capacity"]
plus = model.r6["lane_capacity_plus"]
assert (base, mult, plus, t85.DT) == (70., .6, 2, 10.)
assert rows[14]["demand_arrival_s"] == rows[15]["demand_arrival_s"] == base

lines, start = inspect.getsourcelines(t85.Run.run)
arrival_index = next(i for i,x in enumerate(lines) if "arrival = arr_s" in x)
assert "queue += 1" in lines[arrival_index-1]
before = start + arrival_index
src = textwrap.dedent("".join(lines[arrival_index-3:arrival_index+1]))
assert "arrival -= DT" in src

class Witness(t85.Run):
    def __init__(self):
        super().__init__(model, 0, deterministic=True, raids=False)
        self.receipts, self.arrivals, self.entries = [], [], {}
    def refresh(self):
        if self.level not in self.entries:
            self.entries[self.level] = self.t
        return super().refresh()
    def on_built(self, name, level):
        result=super().on_built(name,level)
        if name.startswith("customer_lane_2"):
            self.receipts.append((name, self.t-self.entries[level], self.lane_on))
        return result
    def passive(self, state):
        return super().passive(state)

def observer(frame, event, arg):
    if event == "call":
        return observer if frame.f_code is t85.Run.run.__code__ else None
    if event == "line" and frame.f_lineno == before:
        v = frame.f_locals
        if v["L"] in (13, 14, 15):
            w = v["self"]
            w.arrivals.append({"lv":v["L"],"at":w.t-w.entries[v["L"]],"lane_on":v["lane"],
                               "cap":v["cap_q"],"timer_reset":v["arr_s"],"queue":v["queue"]})
    return observer

model.levels = model.levels[:15]
sys.settrace(observer)
try:
    w = Witness().run()
finally:
    sys.settrace(None)
assert len(w.level_times)==15
assert [p[2] for p in w.receipts] == [False, False, True]
assert [p[0] for p in w.receipts] == rows[14]["new_content"][0]["step_ids"]
assert all(any(e["lv"] == lv for e in w.arrivals) for lv in (13,14,15))
assert next(e for e in w.arrivals if e["lv"]==15)["at"] == base
assert all(e["cap"] == (cap+plus if e["lane_on"] else cap) for e in w.arrivals)

def queue_control(lane, pause_service):
    # Execute the exact arrival code with the release cap set wide enough
    # not to hide timer or queue behavior. This is not a pacing simulation.
    env = {"DT":t85.DT,"arrival":base,"queue":0,"cap_q":cap+plus*lane,"arr_s":base*(mult if lane else 1.),
           "served":0,"lv":{"demands":100},"allow":100}
    arrivals=[]
    for tick in range(1,101):
        q=env["queue"]
        exec(src,env)
        if env["queue"]>q:
            arrivals.append(tick*t85.DT)
            if not pause_service:
                env["queue"]-=1
                env["served"]+=1
    return {"first":arrivals[0],"next":arrivals[1],"interval":arrivals[1]-arrivals[0],
            "parked_queue":env["queue"],"arrivals":len(arrivals)}

control = {name:{mode:queue_control(active,mode=="service_paused")
                 for mode in ("service_instant","service_paused")}
           for name,active in (("before",False),("after",True))}
assert control["before"]["service_instant"]["interval"] == 70.
assert control["after"]["service_instant"]["interval"] == 50.
assert control["after"]["service_paused"]["parked_queue"] - control["before"]["service_paused"]["parked_queue"] == 2
print(json.dumps({"receipt_trace":w.receipts,"arrivals":w.arrivals,"controlled_queue":control,
                  "nominal_post_upgrade_s":base*mult, "verification":"PASS"},indent=2))
