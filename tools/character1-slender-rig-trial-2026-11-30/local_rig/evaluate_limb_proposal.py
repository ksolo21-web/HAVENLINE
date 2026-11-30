#!/usr/bin/env python3
"""Whole-surface collision proposals for every face changed by a limb-weight fit."""
from pathlib import Path
import sys,json,hashlib,gzip,time
import numpy as np
ROOT=Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'pipeline_tools'));sys.path.insert(0,str(ROOT/'pipeline_tools/deps'))
from render_glb import GLB
import triangle_collision as C
candidate=ROOT/'local_rig/character1-slender-rig-v05.glb';proposal=ROOT/'evidence/rig_v05/limb_weight_fit/proposal-0.18-0.26.npz';out=proposal.parent/'whole-surface-check';out.mkdir(exist_ok=True);m=GLB(candidate);new=np.load(proposal);names=[m.j['nodes'][j]['name'] for j in m.skin['joints']];old=np.zeros((len(m.pos),len(names)));dense=old.copy();np.add.at(old,(np.arange(len(m.pos))[:,None],m.joints),m.weights);np.add.at(dense,(np.arange(len(m.pos))[:,None],new['joints']),new['weights']);changed=np.max(np.abs(dense-old),axis=1)>1e-7;affected=changed[m.faces].any(1);m.joints=new['joints'].astype(int);m.weights=new['weights'];anims={a['name']:i for i,a in enumerate(m.j['animations'])};report={'candidate_sha256':hashlib.sha256(candidate.read_bytes()).hexdigest(),'weight_proposal_sha256':hashlib.sha256(proposal.read_bytes()).hexdigest(),'changed_vertices':int(changed.sum()),'affected_faces':int(affected.sum()),'scope':'Every affected face against the complete triangle surface at representative body poses. Virtual weights only, no exported candidate or approval.','poses':[]};baseline=None
for name,t in [('Rest',0),('Run',.2),('Run',.6),('Walk',.3),('Walk',.72)]:
 p,n=m.pose(None if name=='Rest' else anims[name],t);events,stats=C.scan(p,m.faces,affected)
 if baseline is None:baseline=events
 fresh={k:v for k,v in events.items() if k not in baseline};top=sorted(fresh.values(),key=lambda e:(e['coplanar_overlap_area_m2'],e['intersection_length_m']),reverse=True)[:20]
 for e in top:
  e['source_triangles']=[m.pos[m.faces[e['face_a']]].tolist(),m.pos[m.faces[e['face_b']]].tolist()]
 row={'clip':name,'time':t,'events':len(events),'new_pair_ids_vs_rest':len(fresh),'top_witnesses':top,'stats':stats};report['poses'].append(row);print(json.dumps({k:v for k,v in row.items() if k not in ['top_witnesses','stats']}),flush=True)
 with gzip.open(out/f'{name}-{t:.6f}-events.json.gz','wt') as f:json.dump(list(events.values()),f)
 (out/'report.json').write_text(json.dumps(report,indent=2)+'\n')
