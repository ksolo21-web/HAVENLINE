import json,re,statistics,sys
from pathlib import Path
d=Path(sys.argv[1]); out={}
for mode in ('light','heavy'):
 runs=[]
 count=4119 if mode=='light' else 60119
 for i in range(1,4):
  log=(d/f'{mode}-{i}.log').read_text().splitlines()
  assert not any(l.startswith(("ERROR:","SCRIPT ERROR:")) for l in log)
  rows=[json.loads(l.split(" ",1)[1]) for l in log if l.startswith("T11_BASIC_PLACEMENT ")]
  assert len(rows)==2 and rows[0]['pid']!=rows[1]['pid'] and all(all(r["checks"].values()) for r in rows)
  wall=log[:next(i for i,l in enumerate(log) if l.startswith('POSITIONS '))]
  # Every successful writer attempt begins with restore 1. Read back from the
  # placement encode block to the last two size-matched validation audits.
  start=max(i for i,l in enumerate(wall) if l.startswith('PHASE restore1 '))
  end=next(i for i in range(start,len(wall)) if wall[i].startswith('PHASE stage '))
  prev_stage=max(i for i in range(start) if wall[i].startswith('PHASE stage '))
  details=[]
  for line in wall[prev_stage+1:end]:
   m=re.fullmatch(r'RESTORE_DETAIL keys (\d+) count (\d+) refinery (\d+) n=(\d+)',line)
   if m and int(m[4])==count: details.append(tuple(int(m[k])/1000 for k in (1,2,3)))
  assert len(details)==2,details
  section=wall[start:end]
  vals={bits[1]:int(bits[2])/1000 for line in section if line.startswith('INNER ') for bits in [line.split()]}
  compares=[l.endswith('rebuild=true') for l in section if l.startswith('INNER compare ')]
  assert len(compares)==1 and compares[0]==('stringify' in vals)
  runs.append({"warm_rebuilt":compares[0],"encode_ms":vals,"restore_ms":details,"assertions":sum(len(r["checks"]) for r in rows)})
 out[mode]=runs
(d/'result.json').write_text(json.dumps(out,indent=2)+'\n')
print('mode | receipt keys + per-kind counts + refinery (both restores) | exact cached receipt comparison | payload encoding (including receipt comparison) | digest')
for mode,rs in out.items():
 stats=[statistics.median(x) for x in zip(*(tuple(sum(v[k] for v in r['restore_ms']) for k in range(3)) for r in rs))]
 means=[statistics.median(r['encode_ms'][k] for r in rs) for k in ('compare','encode_total','digest')]
 print(mode, tuple(round(v,2) for v in stats), tuple(round(v,2) for v in means), 'rebuilds',sum(r['warm_rebuilt'] for r in rs))
print('Checks',sum(r['assertions'] for rs in out.values() for r in rs))
