import json,sys
from pathlib import Path
d=Path(sys.argv[1])
def read(n):
 text=(d/(n+".log")).read_text()
 assert not any(l.startswith(("SCRIPT ERROR","ERROR:")) for l in text.splitlines())
 blob=json.loads(next(l.split(" ",1)[1] for l in text.splitlines() if l.startswith("T11_BASIC_PLACEMENT ")))
 assert len(blob["checks"])==10 and all(blob["checks"].values())
 assert blob["checkpoint"]["window_scale"]>1.14
 return blob["checkpoint"]["viewports"]
old=read("baseline")
new=read("candidate")
assert len(old)==len(new)==4
for a,b in zip(old,new,strict=True):
 assert a["controls"]["hint"]["live"]==0 and b["controls"]["hint"]["live"]==1 and b["caption_live"]==1
 b["controls"]["hint"]["live"]=0
 assert a==b and not a["overlaps"]
 assert all(c["inside"] for c in a["controls"].values())
 assert all(min(a["controls"][k]["physical_wh"])>=47.99 for k in ("done","place","back"))
print("RESULT: 20 in-engine checks and four matched native control states")
