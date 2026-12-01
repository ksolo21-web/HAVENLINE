import argparse
import importlib.util
import json
import math
from pathlib import Path

parser=argparse.ArgumentParser()
parser.add_argument("pr_tree",type=Path)
parser.add_argument("t85_tree",type=Path)
args=parser.parse_args()
def read(path):
    return json.loads(path.read_text())
levels=read(args.pr_tree/"Data/levels/world1_l11_l50.json")
early=read(args.pr_tree/"Data/levels/world1_l01_l10.json")
lvl=next(r for r in levels["levels"] if r["local_level"]==11)
counts={k:sum(i["bill"].get(k,0) for i in lvl["items"]) for k in ("coal","fuel")}
assert counts=={k:lvl["bill_bundles"][k] for k in counts}=={"coal":22,"fuel":18}
smoke=next(item["bill"] for item in lvl["items"] if item["id"]=="smokehouse_step1")
assert smoke["coal"]==smoke["fuel"]==1
spec=importlib.util.spec_from_file_location("t85",args.t85_tree/"sim/economy_sim.py")
mod=importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)
model=mod.Model(read(args.t85_tree/"sim/economy_w1.json"))
base=model.r6["base_stations"]
assert base["oil_extractor"]["crude"]==0.1
def away(level, built=(), owned=(), destroyed=(), active=0, away_hours=8):
    persona={"sessions":[[0,1],[away_hours,1]],"dailies":[0]}
    run=mod.Run(model,0,deterministic=True,raids=False,persona=persona)
    run.level=level
    run.owned.update(owned)
    run.built.update(built)
    run.destroyed.update(destroyed)
    run.sess_active=active
    run.st_rates=run.station_rates()
    run.go_away()
    return {"coal":round(run.stock["coal"],9),"crude":round(run.stock["crude"],9),"separate_fuel_balance": "fuel" in run.stock, "cap_hours":run.offline_cap_h()}
results={"L10_no_entitlement":away(10),
         "L11_no_entitlement":away(11),
         "L11_owned":away(11,owned=("oil_extractor",)),
         "L11_marked_destroyed":away(11,owned=("oil_extractor",),destroyed=("oil_extractor",)),
         "L11_negative_gap":away(11,active=8*3600+1),
         "L21_unearned_upgrade_13h":away(21,away_hours=13),
         "L21_earned_upgrade_13h":away(21,away_hours=13,built=("storehouse_upgrade",))}
expected=0.1*model.r6["station_rate_mult"]*model.r6["offline_rate"]*model.r6["offline_cap_h"]*60
assert results["L10_no_entitlement"]["crude"]==results["L11_negative_gap"]["crude"]==0
assert all(math.isclose(results[k]["crude"],expected) and not results[k]["separate_fuel_balance"] for k in ("L11_no_entitlement","L11_owned","L11_marked_destroyed"))
assert results["L21_unearned_upgrade_13h"]["cap_hours"]==8 and results["L21_earned_upgrade_13h"]["cap_hours"]==12
assert results["L21_unearned_upgrade_13h"]["crude"]==52.8 and results["L21_earned_upgrade_13h"]["crude"]==79.2
ids=sorted({item["id"] for row in early["levels"]+levels["levels"] for item in row["items"] if any(x in item["id"] for x in ("oil","crude","refin"))})
print(json.dumps({"level_11_energy":counts,"first_smokehouse_bill":smoke,
                  "away_model":results,"expected_model_crude":expected,
                  "related_authored_purchase_ids":ids},indent=2))
