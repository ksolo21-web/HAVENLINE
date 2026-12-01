"""Verify draft W1-L11..50 data and the joined W1-L01..50 economy (stdlib only)."""
import csv
import hashlib
import json
import re
import sys
from collections import Counter
from decimal import Decimal
from pathlib import Path

HERE = Path(__file__).resolve().parent
KINDS = "wood stone meat planks blocks coal fuel slate metal steel frame".split()
PIN = "843a0240ca59560d1e8f37d8d124fc0e08decb111f9cffabdcc45e19e0889998"
RAW_FACTOR = dict.fromkeys(KINDS, 1) | {"steel": 3, "frame": 6}
NAMED = {12: ("orbit_upgrade_9", {"stone":18,"meat":8}),
         **{i: ("survivor_recruit", {"wood":8}) for i in (14,22,30,38)},
         15: ("tower_L2", {"wood":8,"stone":8}), 25: ("tower_L3", {"wood":10,"stone":12}),
         35: ("tower_L4", {"wood":12,"stone":16}), 45: ("tower_L5", {"wood":16,"stone":18})}
BANDS = {11:(7,3,7,1,50), 21:(9,3,8,2,52), 31:(10,4,10,2,54), 41:(11,5,10,3,56)}
PET = re.compile(r"(?:^|[^a-z])(?:owl|pet|pets|companion|companions)(?:$|[^a-z])", re.I)
PAYWALL = re.compile(r"price_usd|gems?|iap|sku|loot_?box|gacha|energy_?wall|forced_?ads?|pay_?to_?skip|premium_?(?:currency|spend)", re.I)
TRUCK = {"snow_garage","snow_truck"}

def money_fields(x):
    if isinstance(x, dict):
        return any(PAYWALL.fullmatch(k) or money_fields(v) for k,v in x.items())
    if isinstance(x, list):
        return any(money_fields(v) for v in x)
    return False

def rises(steps):
    return all(b > a for a,b in zip(steps, steps[1:]))

def raw_projects(level):
    return sum(RAW_FACTOR[k]*q for item in level["items"] if "_project_" in item["id"] for k,q in item["bill"].items())

def run(csv_path):
    draft = json.loads((HERE/"world1_l11_l50.json").read_text())
    first = json.loads((HERE/"world1_l01_l10.json").read_text())
    csv_bytes = csv_path.read_bytes()
    rows = list(csv.DictReader(csv_bytes.decode().splitlines()))
    indices = list(range(11,51))
    levels = draft["levels"]
    all_levels = first["levels"] + levels
    bad = 0
    def report(label, ok, detail=""):
        nonlocal bad
        print(("PASS  " if ok else "FAIL  ") + label + (f"  {detail}" if detail else ""))
        bad += not ok
    for i,n in enumerate(indices):
        key = f"W1-L{n:02}"
        if i >= len(rows) or i >= len(levels):
            report(key, False, "missing CSV or JSON record")
            continue
        l,r = levels[i],rows[i]
        issues=[]
        def require(condition, error):
            if not condition: issues.append(error)
        require(set(l) == (set(first["levels"][-1]) | ({"exit","exit_requires"} if n==50 else set())), "shape")
        require((l["level_key"],l["world_id"],l["local_level"],l["campaign_ordinal"])==(key,"world_01",n,n) and int(r["Level"])==n and l["band"]==r["Band"],"identity")
        bill = {k:int(r[f"Bill {k} (b)"]) for k in KINDS}
        require(l["bill_bundles"]==bill and all(type(q) is int and q>=0 for q in l["bill_bundles"].values()),"bill kinds or quantities")
        sums=Counter(); items=l["items"]
        require([x["id"] for x in items]==r["Build items"].split("; "),"CSV item IDs or order")
        projects=[x for x in items if "_project_" in x["id"]]
        named=[x for x in items if x not in projects]
        require([(x["id"],x["bill"]) for x in named]==([NAMED[n]] if n in NAMED else []),"named quotes")
        for x in items:
            sums.update(x["bill"])
            require(all(k in KINDS and type(q) is int and q>0 for k,q in x["bill"].items()),"item amount")
        require(sums==Counter(bill) and sum(sums.values())==l["bill_total_bundles"]==int(r["Bill total (b)"]),"item sum by kind / total")
        require(raw_projects(l)+sum(RAW_FACTOR[k]*q for x in named for k,q in x["bill"].items())==l["raw_equiv_bundles"]==int(r["Raw-equiv (b)"]),"raw equivalent")
        require(l["wood_eq_bundles"]==float(r["Wood-eq (b)"]) and l["scarcity_index"]==float(r["Scarcity idx"]),"wood-equivalent/scarcity")
        m=l["minutes"]
        require(all(m[k]==float(r[c]) for k,c in (("model","Model min"),("p50","p50 min"),("p90","p90 min"))) and m["max_allowed"]==round(m["model"]*2,1),"minutes")
        d=l["customer_demands"]; sizes=l["order_sizes_frozen"]
        require(d==int(r["Demands"]) and l["goods_per_demand"]==float(r["Goods per demand"]) and l["demand_arrival_s"]==70,"demand inputs")
        require(d>0 and len(sizes)==d and all(type(x) is int and x>0 for x in sizes) and abs(sum(sizes)-d*(1+(n-1)/11))<=0.500000001,"frozen order sizes")
        raid=l["raid"]
        require(f"{raid['raiders_incl_alphas']}w/{raid['alphas']}a"==r["Raid size (w/a)"] and raid["gate_hp"]==int(r["Gate HP"]) and raid["test_fixture"]["seed"]==113000+n,"raid or seed")
        b=(n-1)//10*10+1
        require((l["resource_types"],l["recipes"],raid["raiders_incl_alphas"],raid["alphas"],raid["gate_hp"])==BANDS[b] and l["resource_types"]==int(r["Types"]) and l["recipes"]==int(r["Recipes"]),"band types/recipes/raid")
        prev=all_levels[n-2]["end_state"]; end=l["end_state"]
        require(l["start_state"]==prev and end==(prev|{"axes":int(r["Axes"]),"survivors":int(r["Survivors"]),"tower_level":int(r["Tower level"]),"truck":r["Truck"]=="yes"}),"camp state joins")
        require(l["prerequisites"][0]==f"W1-L{n-1:02} complete" and l["ftue"] is False,"prior completion/FTUE")
        added={11:["coal","fuel"],21:["slate","metal"],31:["steel"],41:["frame"]}.get(n,[])
        require(l["unlocks"]==added+[item["id"] for item in named] and all(bill[k]==0 for k,lv in zip(KINDS[5:],(11,11,21,21,31,41)) if n<lv),"unlock/available kinds")
        report(key, not issues, "; ".join(issues))
    report("source CSV unchanged", hashlib.sha256(csv_bytes).hexdigest()==PIN)
    report("v2 exact local level coverage", draft["schema"]==first["schema"] and draft["schema"].split(" ",1)[0]=="havenline.world_levels.v2" and len(rows)==40 and [l["local_level"] for l in all_levels]==list(range(1,51)))
    med=[Decimal(str(x["minutes"]["p50"])) for x in all_levels]
    we=[x["wood_eq_bundles"] for x in all_levels]
    report("M1 rising p50 and wood-equivalent L01→L50", rises(med) and rises(we))
    report("join L10→L11", med[10]>med[9] and we[10]>we[9] and levels[0]["start_state"]==first["levels"][-1]["end_state"])
    # Reproduce Compass's G-M2 guard on its published L3–L10 domain.
    # For the joined curve, expand processed steel and frames into input bundles,
    # as in T85 rev 4 and the existing campaign M2 rule.
    compass_raw = [sum(sum(i["bill"].values()) for i in l["items"] if "_project_" in i["id"]) for l in first["levels"]]
    report("G-M2 raw project bundles strictly rise L3→L10 (one-off unlocks excluded)",
           rises(compass_raw[2:]), str(compass_raw[2:]))
    raw = [raw_projects(l) for l in all_levels]
    dips = [f"L{i:02}→L{i+1:02}: {raw[i-1]}→{raw[i]}" for i in range(2,50) if raw[i]<=raw[i-1]]
    report("M2 L10→L50 project piles rise", rises(raw[9:]))
    report("M2 expanded raw PROJECT piles rise L03→L50 (exclude named unlocks)", not dips, "; ".join(dips))
    bill=[l["bill_total_bundles"] for l in all_levels]
    report("S1 smooth p50 and L31→L50 bill ratios", all(Decimal("-0.5")<=b-a<=3 for a,b in zip(med[1:],med[2:])) and all(b*100<=a*115 for a,b in zip(bill[29:],bill[30:])))
    report("G1 p90 ≤45 min through L30 and ≤120 min thereafter", all(l["minutes"]["p90"] <= (45 if l["local_level"]<=30 else 120) for l in all_levels))
    report("P3 pets optional (no pet items, prerequisites, or exit requirements)", not any(PET.search(json.dumps([l["items"],l["prerequisites"],l.get("exit_requires",{})])) for l in all_levels))
    report("T1 garage/truck only newly unlocked at L10", [l["local_level"] for l in all_levels if TRUCK.intersection(x["id"] for x in l["items"])]==[10] and TRUCK<=set(first["levels"][-1]["unlocks"]) and not any(TRUCK.intersection(l["unlocks"]) for l in levels) and all(l["start_state"]["truck"] for l in levels))
    report("Units for all eleven bill kinds", all(draft["units"].get(k,"").strip() for k in KINDS))
    report("Pledge (no monetization fields, access or bill items)", not money_fields(draft) and not money_fields(first) and not any(PAYWALL.fullmatch(i["id"]) for l in all_levels for i in l["items"]))
    hours=sum(med)/60
    report("Campaign p50 sum (32–40 h; flag above 36 h)", 32<=hours<=40, f"{hours:.2f} h" + (" (above 36 h)" if hours>36 else ""))
    print("RESULT: " + ("FAIL" if bad else "PASS"))
    return int(bool(bad))

if __name__=="__main__":
    try:
        sys.exit(run(Path(sys.argv[1]) if len(sys.argv)>1 else HERE/"t85_rev4_w1_l11_l50.csv"))
    except (ValueError, KeyError, IndexError, TypeError, OSError) as exc:
        print(f"FAIL  invalid input: {exc}\nRESULT: FAIL")
        sys.exit(1)
