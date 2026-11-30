"""Measure the actual projected symbol on each native PNG without auto-contrast."""
import json
import sys
from pathlib import Path
import numpy as np
from PIL import Image

base=Path(sys.argv[1])
route=json.loads((base/'Route.json').read_text())
rows={r['tick']:r for r in route['samples']}
shots={}
for name in ['00a-Pursuing','01b-Active-attack','01c-Closing-jaws','01d-Impact','02c-Defeated']:
    shot=route['wayfinding_stills'].get(name)
    if not shot: continue
    sample=rows[shot['render_tick']]
    wolf=next(w for w in sample['local_warnings'] if w['id']==sample['local_warnings'][0]['id'])
    a=np.array(Image.open(base/(name+'.png')).convert('RGB'))/255.
    x,y=wolf['center_px']
    rad=wolf['half_px']
    x0=max(0,round(x-rad));y0=max(0,round(y-rad))
    x1=min(a.shape[1],round(x+rad));y1=min(a.shape[0],round(y+rad))
    cut=a[y0:y1,x0:x1]
    linear=np.where(cut<=.04045,cut/12.92,((cut+.055)/1.055)**2.4)
    lum=linear @ np.array([.2126,.7152,.0722])
    entry={'tick':sample['tick'],'engine_frame':sample['movie_process'],'health':sample['hp'],'hud':sample['warning'],'wolf':wolf,'crop_xyxy':[x0,y0,x1,y1]}
    if wolf['mark'] and cut.size:
        # Count strong luma separation in the projected mark at native resolution.
        # Rendered-crop contrast is separate from the texture's direct contrast assay.
        dark,light=np.percentile(lum,[5,90])
        entry.update({'projected_diameter_px':rad*2,'luminance_p05':float(dark),'luminance_p90':float(light),'rendered_local_contrast':float((light+.05)/(dark+.05)),'raw_dark_pixels':int((lum<.18).sum()),'raw_light_pixels':int((lum>.63).sum())})
    shots[name]=entry
report={'runtime_layout':route['runtime_layout'],'samples':len(rows),'shots':shots,'earliest_losing_hp':next((r['tick'] for r in rows.values() if r['hp']<next(iter(rows.values()))['hp']),None)}
(base/'Local-warning-readback.json').write_text(json.dumps(report,indent=2)+'\n')
for name,row in shots.items(): print(name,row['tick'],row['wolf']['mark'],row.get('rendered_local_contrast'))
