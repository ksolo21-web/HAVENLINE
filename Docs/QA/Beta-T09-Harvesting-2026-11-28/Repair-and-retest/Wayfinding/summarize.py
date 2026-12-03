from pathlib import Path
import hashlib,json,sys
p=Path(sys.argv[1]); d=json.loads((p/'Route.json').read_text()); ck=json.loads((p/'Route-checks.json').read_text()); rows=d['samples']
def metric(field, group): return min((r['stick_clearance'][field] for r in group),default=None)
control_rows=[r for r in rows if r.get('stick_clearance',{}).get('visible')]
out={'layout':d['runtime_layout'],'route':d['route'],'checks_passed':sum(ck['checks'].values()),'failed_checks':[k for k,v in ck['checks'].items() if not v],'captions_shown':sum(r.get('choice_visible',False) for r in rows),'clearance_unit':'logical canvas pixels beyond actual drawn ring radius 52 incl antialias, thumb radius 22 incl shadow','stick':{},'native_pictures':{}}
for key,group in [('all',control_rows),('resting',[r for r in control_rows if r['stick_clearance']['resting']]),('actively_dragged',[r for r in control_rows if not r['stick_clearance']['resting'] and r['stick_clearance']['ring_center']!=r['stick_clearance']['thumb_center']])]:
 out['stick'][key]={'samples':len(group),'minimum_ring_edge_gap':metric('ring_edge_gap',group),'minimum_thumb_edge_gap':metric('thumb_edge_gap',group)}
for k,x in d['wayfinding_stills'].items():
 row=next(r for r in rows if r['tick']==x['tick'])
 out['native_pictures'][k]=dict(x,sha256=hashlib.sha256((p/(k+'.jpg')).read_bytes()).hexdigest(),sample={key:row[key] for key in ('step','area_cue','inside','orbit_active','gate','gate_angle','pack_access','caption_layout','choice_contact','stick_clearance','pack_layout') if key in row})
(p/'Visual-checks.json').write_text(json.dumps(out,indent=2)+'\n')
print(p, out['layout'],out['failed_checks'],out['stick'])
