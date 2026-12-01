#!/usr/bin/env python3
"""Compare exact T85 raid gate bills with the published contract evaluator."""
import hashlib
import importlib.util
import json
import sys
from pathlib import Path

pinned, draftroot = map(Path, sys.argv[1:3])
def load_module(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    out = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(out)
    return out

draft=json.loads((draftroot/"Data/levels/world1_l11_l50.json").read_text())
for file,h in draft["source"]["files_sha256"].items():
    assert hashlib.sha256((pinned/file).read_bytes()).hexdigest()==h, file
sim=load_module("economy_sim",pinned/"sim/economy_sim.py")
verifier=load_module("verify_world1_l11_l50",draftroot/"Data/levels/verify_world1_l11_l50.py")
data=json.loads((pinned/"sim/economy_w1.json").read_text())
model=sim.Model(data)
# Fixture only: direct all the given hit points into the gate, isolate the
# real apply_damage() bill path while preserving the authored HP by band.
model.p["raid"]["gate_share"]=1.0
rule=draft["rules"]["repair"]
assert {"gates","fences"}<=set(rule["applies_to"])
assert set(x["id"] for l in draft["levels"] for x in l["items"]).isdisjoint({"gate","fence"})
bands=[]
for band in model.p["raid"]["gate_hp_by_band"]:
    L,hp=band["from_level"],band["hp"]
    run=sim.Run(model,0,deterministic=True,raids=False)
    run.level=L
    cases={}
    for missing in range(1,hp+1):
        r=run.apply_damage(missing,False,model.state_at(L))
        assert len(r["bills"])==1 and r["bills"][0][0]=="gate" and not r["rebuys"]
        cases[missing]=r["bills"][0][1]
    candidates={}
    mismatches_by_material={}
    for material in ("wood","stone"):
        # Any possible matching price must also match the formula at 100%
        # HP loss; stop once the evaluated whole-number bill exceeds it.
        price=1
        options=[]
        while verifier.repair_quote(rule,"gates",{material:price},hp,hp)[material]<=cases[hp][material]:
            if verifier.repair_quote(rule,"gates",{material:price},hp,hp)[material]==cases[hp][material]:
                mismatches=[m for m,b in cases.items()
                            if b[material]!=verifier.repair_quote(rule,"gates",{material:price},m,hp)[material]]
                options.append((price,mismatches))
            price+=1
        candidates[material]=[p for p, ms in options if not ms]
        mismatches_by_material[material]={str(p):ms for p,ms in options}
    bands.append({"from_level":L,"hp":hp,"native_model_samples":{str(k):cases[k] for k in (1,hp//2,hp)},
                  "exactly_matching_integer_price":candidates,"mismatches_given_matching_full_damage":mismatches_by_material})
assert bands[1]["native_model_samples"]["50"]=={"wood":13,"stone":5}
assert bands[1]["exactly_matching_integer_price"]["stone"]==[]
print(json.dumps({"model_equipment_damage_targets":list(sim.EQUIP),"bands":bands,
                  "verification":"PASS: reproduced rule mismatch and incompatible L11 stone bill curve"},indent=2))
