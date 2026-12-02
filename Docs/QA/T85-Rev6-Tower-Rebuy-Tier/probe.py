"""Exercise pinned model's destruction, rebuy, repair and raid response."""
import copy
import importlib.util
import json
import sys
from pathlib import Path
root, draft_root = map(Path, sys.argv[1:3])
spec = importlib.util.spec_from_file_location("econ", root/"sim/economy_sim.py")
econ = importlib.util.module_from_spec(spec)
spec.loader.exec_module(econ)
model = econ.Model(json.loads((root/"sim/economy_w1.json").read_text()))
draft = json.loads((draft_root/"Data/levels/world1_l11_l50.json").read_text())
cases=[]
for tier in range(2,6):
    row=next(x for x in draft["levels"] if x["start_state"]["tower_level"]==tier)
    level=row["local_level"]
    run=econ.Run(copy.deepcopy(model), 0, deterministic=True, raids=False)
    run.level=level
    run.owned={"tower"}
    run.built={"watchtower"}
    st=run.m.state_at(level)
    assert st["tower_level"]==tier
    lost=run.apply_damage(0,True,st)
    assert run.destroyed=={"tower"} and lost["rebuys"]==[("tower",{"wood":12,"stone":10})]
    assert not run.pay_repairs()
    run.repair_queue=[("tower",{"wood":12,"stone":10},True)]
    assert not run.pay_repairs() and run.destroyed=={"tower"}
    run.stock.update(wood=12,stone=10)
    assert run.pay_repairs() and not run.destroyed and not run.repair_queue
    assert run.stock["wood"]==run.stock["stone"]==0 and not run.pay_repairs()

    counterfactual=copy.deepcopy(run)
    native_state=counterfactual.m.state_at
    counterfactual.m.state_at=lambda L: {**native_state(L),"tower_level":1}
    assert run.m.state_at(level)["tower_level"]==tier
    assert counterfactual.m.state_at(level)["tower_level"]==1

    def check(scoped):
        m=scoped.m
        st=m.state_at(level)
        # Isolate tower repair cost: all incoming damage is to the sole owned equipment.
        m.p["raid"]["gate_share"]=0
        hp=m.c["site_max_hp"]["tower"]
        hit=hp//2
        partial=scoped.apply_damage(hit,False,st)
        quote=dict(partial["bills"])["tower"]
        assert not partial["rebuys"]
        # Keep the authored player/truck/survivor presence for a separate raid comparison.
        m.p["raid"]["gate_share"]=model.p["raid"]["gate_share"]
        _,secs=scoped.resolve_raid(level)
        tl=m.r["tower_ladder"][st["tower_level"]-1]
        return {"effective_tier":st["tower_level"],"half_hp_missing":hit,"max_hp":hp,"repair_quote":quote,
          "bolt_damage":tl["damage"],"bolt_interval_s":tl["interval"],"raid_site_damage":scoped.last_dmg,"raid_seconds":secs}
    got, reset=check(run),check(counterfactual)
    assert got["repair_quote"]!=reset["repair_quote"] and got["bolt_interval_s"]<reset["bolt_interval_s"]
    cases.append({"level":level,"rebuy":dict(lost["rebuys"])["tower"],"pinned_rebuy":got,"diagnostic_tier_reset":reset})
print(json.dumps(cases,indent=2))
