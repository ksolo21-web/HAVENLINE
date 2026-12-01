#!/usr/bin/env python3
"""Trace real T85 rev 6 Run.run() without editing the model or its prices."""
import importlib.util
import inspect
import json
import sys
import tempfile
from pathlib import Path

root = Path(sys.argv[1])
pr = Path(sys.argv[2])
source = root / "sim/economy_sim.py"
temp = tempfile.TemporaryDirectory(prefix="havenline-t85-market-")
gated = "--gate-jerky" in sys.argv
if gated:
    before = source.read_text()
    old = 'machine_ok = dd["machine"] not in self.destroyed and not (g == "meal" and "hearth" in self.destroyed)'
    new = old + ' and (g != "jerky" or "smokehouse" in self.built)'
    assert before.count(old) == 1
    source = Path(temp.name) / source.name
    source.write_text(before.replace(old, new))
spec = importlib.util.spec_from_file_location("t85", source)
mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)
data = json.loads((root / "sim/economy_w1.json").read_text())
draft = json.loads((pr / "Data/levels/world1_l11_l50.json").read_text())
model = mod.Model(data)
model.levels = model.levels[:11]
lines, start_line = inspect.getsourcelines(mod.Run.run)
mark_service = start_line + next(i+2 for i,line in enumerate(lines) if "self.cash += m.c" in line)
assert "self.mark()" in lines[mark_service-start_line+1]
service_line = mark_service+1

class Witness(mod.Run):
    def __init__(self, clear_l11_stock):
        super().__init__(model, 0, deterministic=True, raids=False)
        self.clear_l11_stock = clear_l11_stock
        self.log = []
        self.enter = None
    def refresh(self):
        if self.level == 11 and self.enter is None:
            self.enter = self.t
            if self.clear_l11_stock:
                for k in self.stock: self.stock[k] = 0
            self.log.append({"event":"enter", "stock":dict(self.stock), "owned":sorted(self.owned)})
        return super().refresh()
    def mark(self):
        frame = sys._getframe(1)
        if self.level == 11 and frame.f_code is mod.Run.run.__code__ and frame.f_lineno == service_line:
            loc = frame.f_locals
            self.log.append({"event":"sale", "played_seconds":self.t-self.enter,
                             "product":loc["g"],"quantity":loc["gq"],
                             "served":loc["served"],"machine":loc["dd"]["machine"],
                             "smokehouse_complete":"smokehouse" in self.built,
                             "paid_l11_items":[n for n in loc["names"] if n in self.built]})
        return super().mark()
    def on_built(self, name, level):
        if level == 11 and (name == "smokehouse" or name.startswith("smokehouse_step")):
            self.log.append({"event":"paid", "item":name, "played_seconds":self.t-self.enter})
        return super().on_built(name, level)

results={}
for label, flag in (("inherited_stock",False), ("zero_stock",True)):
    state=Witness(flag).run()
    assert len(state.level_times)==11
    paid=next(e for e in state.log if e.get("item")=="smokehouse")
    sale=next(e for e in state.log if e["event"]=="sale")
    assert sale["product"]=="jerky" and sale["machine"]=="smokehouse"
    assert sale["smokehouse_complete"] == gated
    if gated:
        assert sale["played_seconds"] >= paid["played_seconds"]
    else:
        assert sale["played_seconds"] < paid["played_seconds"]
    assert sum(e["event"]=="sale" for e in state.log)==draft["levels"][0]["customer_demands"]
    results[label]=state.log
print(json.dumps({"scope":"actual deterministic source simulator, L1 through L11, no raids or offline credit", "local_only_eligibility_guard":gated,"cases":results},indent=2))
