#!/bin/bash
# usage: HW=.. G0=.. G1=.. SMI=.. BAND=.. sweep.sh tag
cd /workspace/c1-rig-test/handfix-loom
venv/bin/python scripts/build_handfix.py > /dev/null && venv/bin/python scripts/write_glb.py >/dev/null && venv/bin/python scripts/metrics.py work/after_rigged.glb after work/sweep_$1.json > /dev/null 2>&1
venv/bin/python - "$1" <<'PY'
import json,sys
r=json.load(open(f'work/sweep_{sys.argv[1]}.json'))
row=[sys.argv[1]]
for p in ['curl','fist','spread']:
    for s in ['Left','Right']:
        x=r['poses'][p][s]; row.append(f"{p[:2]}{s[0]} kb_p99={x['knuckle_band']['p99_stretch']} kb>1.5={x['knuckle_band']['edges_gt1p5']} h>1.5={x['hand']['edges_gt1p5']} hmax={x['hand']['max_stretch']} tri={x['tri_intersections']}")
print(' | '.join(row)); print(' tear',max(r['poses'][p]['tear_mm'] for p in r['poses']),'iso worst',max(v['worst_neighbour_p95_mm'] for v in r['finger_isolation'].values()))
PY
