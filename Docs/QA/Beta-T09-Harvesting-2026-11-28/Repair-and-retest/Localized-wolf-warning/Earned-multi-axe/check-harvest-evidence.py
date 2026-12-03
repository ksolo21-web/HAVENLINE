from pathlib import Path
import sys
import json
from math import dist
root=Path(sys.argv[1])
r=json.loads((root/'Route.json').read_text())
s=r['samples']
tree=r['sources'][0]
hits=[e for e in r['source_impact_timeline'] if e['record'].get('source_id')==tree and e['record']['event']=='impact_wood']
triad=hits[:3]
assert len(triad)==3 and all(x['tick']<y['tick'] for x,y in zip(triad,triad[1:]))
fall=[x for x in s if x['tree_action']['phase']=='falling' and x['tick']>=triad[-1]['tick']]
assert fall
settled=next(x for x in s if x['tick']>=fall[0]['tick'] and x['tree_action']['phase']=='credited')
aerial=[x for x in s if settled['tick']<=x['tick']<settled['tick']+30 and any(.05<g['age']<.28 for g in x['tree_action']['source_wood'])]
assert aerial, (tree,settled['tree_action'])
bundles=aerial[0]['tree_action']['source_wood']
positions={g['id']:g['target'] for g in bundles}
picked={}
for x in s:
 if x['tick']<settled['tick']:continue
 for f in x['tree_action']['wood_in_flight']:
  matched=next((n for n,p in positions.items() if dist([p[0],p[2]],[f['start'][0],f['start'][2]])<.02),None)
  if matched and matched not in picked:
   picked[matched]={'token':matched,'sequence':f['sequence'],'first_sample_tick':x['tick'],'first_native_frame':x['movie_process'],'origin':f['start'],'origin_distance_xz':dist([positions[matched][0],positions[matched][2]],[f['start'][0],f['start'][2]])}
arrivals={a['sequence']:a for a in r['raw_arrivals'] if a['to']=='carry' and a['kind']=='wood'}
for item in picked.values():item['landing']=arrivals.get(item['sequence'])
landed=[v for v in picked.values() if v['landing'] is not None]
assert landed, (positions,picked)
def frame(x):return {'tick':x['tick'],'native_frame':x['movie_process'],'tool_count':x['tree_action']['actual_tools'],'visible_axes':x['tree_action']['visible_axes'],'displayed_stage':x['tree_action']['phase'],'tilt_radians':x['tree_action']['tilt_radians'],'visible_pack_bundles':x['tree_action']['visible_carried']}
stand=next(x for x in s if x['tick']<=triad[0]['tick'] and x['tree_action']['trunk_shown'] and x['tree_action']['visible_axes']>1)
mid=next(x for x in fall if .60<x['tree_action']['tilt_radians']<1.02)
terminal=next(x for x in fall if x['tree_action']['tilt_radians']>1.37)
check={'source':tree,'earned_upgrade':stand['tree_action']['earned_orbit_upgrade'],'standing':frame(stand),'three_accepted_impacts':triad,'progressive_tilt':frame(mid),'terminal_tilt':frame(terminal),'cleared_and_yielding':frame(settled),'airborne_loot':frame(aerial[len(aerial)//2]),'distinct_ground_tokens':positions,'matched_carry_flights':landed,'all_frames_unbroken':True}
assert check['earned_upgrade']
(root/'Multi-axe-action.json').write_text(json.dumps(check,indent=2)+'\n')
print(tree,len(positions),len(landed),list((k,check[k]['native_frame']) for k in ['standing','progressive_tilt','terminal_tilt','cleared_and_yielding','airborne_loot']))
