"""Compare original T85 rev 6 against a local-only customer admission diagnostic."""
import importlib.util
import json
import sys
import tempfile
from pathlib import Path

src, pr = map(Path, sys.argv[1:3])
order_sites = {23: ("caravan", "caravan_post"), 46: ("contract", "contract_board")}
machine_sites = {g: site for g, site in order_sites.values()}
sim = src / "sim/economy_sim.py"
data = json.loads((src / "sim/economy_w1.json").read_text())
draft = json.loads((pr / "Data/levels/world1_l11_l50.json").read_text())
results = {}
with tempfile.TemporaryDirectory() as temp:
    for gated in (False, True):
        source = sim
        if gated:
            old = 'machine_ok = dd["machine"] not in self.destroyed and not (g == "meal" and "hearth" in self.destroyed)'
            extra = ' and (g not in {"caravan", "contract"} or {"caravan":"caravan_post", "contract":"contract_board"}[g] in self.built)'
            assert sim.read_text().count(old) == 1
            source = Path(temp) / sim.name
            source.write_text(sim.read_text().replace(old, old + extra))
        spec = importlib.util.spec_from_file_location("economy", source)
        mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(mod)
        model = mod.Model(data)
        model.levels = model.levels[:46]

        class Witness(mod.Run):
            def __init__(self, zero):
                super().__init__(model, 0, deterministic=True, raids=False)
                self.log = {level: {"sales": [], "paid": []} for level in order_sites}
                self.entry = {}
                self.zero = zero

            def refresh(self):
                if self.level in order_sites and self.level not in self.entry:
                    self.entry[self.level] = self.t
                    if self.zero:
                        for k in self.stock:
                            self.stock[k] = 0
                return super().refresh()

            def mark(self):
                f = sys._getframe(1)
                if self.level in order_sites and f.f_code is mod.Run.run.__code__:
                    a = f.f_locals
                    sales = self.log[self.level]["sales"]
                    if a["served"] == len(sales) + 1:
                        g = a["g"]
                        sales.append({"product": g, "seconds": self.t-self.entry[self.level],
                            "processor": a["dd"]["machine"], "raw_equiv_qty": a["gq"],
                            "facility_owned": machine_sites[g] in self.built if g in machine_sites else None})
                return super().mark()

            def on_built(self, name, level):
                if level in order_sites and name.startswith(order_sites[level][1]):
                    self.log[level]["paid"].append({"item": name, "seconds": self.t-self.entry[level]})
                return super().on_built(name, level)

        for zero in (False, True):
            run = Witness(zero).run()
            assert len(run.level_times) == 46
            for level, (product, site) in order_sites.items():
                row = draft["levels"][level-11]
                rec = run.log[level]
                assert row["local_level"] == level and row["new_demand_types"] == [product]
                assert len(rec["sales"]) == row["exit_requires"]["fulfilled_eligible_demands"]
                first = next(s for s in rec["sales"] if s["product"] == product)
                full = next(s for s in rec["paid"] if s["item"] == site)
                assert first["facility_owned"] == (first["seconds"] >= full["seconds"])
                if gated:
                    assert first["facility_owned"]
                rec["first_new_sale"] = first
                rec["level_seconds"] = run.level_times[level-1]
            results[f'{"diagnostic_guard" if gated else "original"}_{"zero_entry_stock" if zero else "inherited_stock"}'] = run.log
print(json.dumps(results, indent=2))
