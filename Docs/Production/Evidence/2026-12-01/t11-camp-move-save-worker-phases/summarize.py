import json,re,sys
from pathlib import Path
d=Path(sys.argv[1]); out={}
for mode in ("light","heavy","locked"):
    runs=[]
    for i in (1,2,3):
        lines=(d/f"{mode}-{i}.log").read_text().splitlines()
        proofs=[json.loads(line.split(" ",1)[1]) for line in lines if line.startswith("T11_BASIC_PLACEMENT ")]
        assert len(proofs)==2 and proofs[0]["pid"]!=proofs[1]["pid"]
        assert all(all(x["checks"].values()) for x in proofs)
        cp=proofs[0]["checkpoint"]; assert cp["fault"]==(mode=="locked")
        block={}
        for line in lines[:next(i for i,l in enumerate(lines) if l.startswith("POSITIONS "))]:
            if not line.startswith("PHASE "):continue
            name,micros,*extra=line.split()[1:]
            if name=="restore1":block={}
            block[name]=int(micros)/1000
            if name=="restore1":block["actual_receipts"]=int(extra[0].split("=")[1])
            if name=="lock":block["lock_obtained"]=extra[0]=="ok=true"
        assert set(block)==({"restore1","actual_receipts","lock","lock_obtained"} if mode=="locked" else {"restore1","actual_receipts","lock","lock_obtained","primary","restore2","encode","stage"})
        assert block["lock_obtained"]!=(mode=="locked")
        assert block["actual_receipts"]==cp["receipt_count"]+119
        runs.append({"run":i,"worker_ms":block,"camp_move":cp,"assertions":sum(len(x["checks"]) for x in proofs)})
    out[mode]=runs
print(json.dumps(out,indent=2))
