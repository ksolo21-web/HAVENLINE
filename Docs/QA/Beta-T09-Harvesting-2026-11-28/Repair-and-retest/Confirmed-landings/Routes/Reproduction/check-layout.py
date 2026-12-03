import json
import sys
from pathlib import Path

folder = Path(sys.argv[1])
route = json.loads((folder / 'Route.json').read_text())
samples = route['samples']
geometry = [sample['compass_layout'] for sample in samples]
failures = [
    {'tick':sample['tick'], 'objective':sample['objective'], **sample['compass_layout']}
    for sample in samples if sample['compass_layout']['overlap_area'] > 0
]
receipts = {}
for shot in ['01b-Active-attack', '02a-Landed-pickup', '02b-Choice-at-real-contact', '06b-Shelves-filling', '06c-Shelves-delivered']:
    if shot in route['wayfinding_stills']:
        tick = route['wayfinding_stills'][shot]['render_tick']
        row = next(sample for sample in samples if sample['tick'] == tick)
        receipts[shot] = {k:row[k] for k in ['tick','objective','warning','feedback_header','compass_layout']}
result={'scene':route['scene'],'layout':route['runtime_layout'],'sample_count':len(samples),'interval_seconds':1/30,'overlapping_intervals':failures,'critical_frames':receipts,'passed':not failures}
(folder/'HUD-geometry.json').write_text(json.dumps(result,indent=2)+'\n')
print(folder, len(samples), len(failures),'overlapping intervals')
if failures:
    print(failures[:2])
    sys.exit(1)
