from pathlib import Path
import sys,json,time,hashlib,gzip
import numpy as np
H=Path(__file__).resolve().parent;R=H.parents[1];sys.path.insert(0,str(R/'pipeline_tools/deps'));sys.path.insert(0,str(R/'recovered_checkpoint/pipeline_tools'))
from render_glb import GLB
import full_surface_delta_scan as C
import conservative_aabb
P=R/'local_rig/character1-slender-rig-v04.glb';SHA='ad5cdacb3a54f4f3d52ed9a37ffc5a2e6910e4a2fd974f460a2fe7239613c77b';assert hashlib.sha256(P.read_bytes()).hexdigest()==SHA
out=H/'collision_quick';out.mkdir(exist_ok=True);m=GLB(P);face=m.faces;mask=np.ones(len(face),bool);anims={a['name']:i for i,a in enumerate(m.j['animations'])};names=[m.j['nodes'][j].get('name',str(j)) for j in m.skin['joints']]
validation=C.synthetic_checks();(out/'algorithm-validation.json').write_text(json.dumps(validation,indent=2)+'\n')
def weights(fid):
 dense=np.zeros(len(names));ids=face[fid];np.add.at(dense,m.joints[ids].reshape(-1),m.weights[ids].reshape(-1)/3);q=np.argsort(dense)[::-1][:5];return {names[j]:float(dense[j]) for j in q if dense[j]>.0001}
def region(fid):
 p=m.pos[face[fid]];return {'source_bounds':[p.min(0).tolist(),p.max(0).tolist()],'mean_influences':weights(fid),'vertex_ids':face[fid].tolist()}
summary={'candidate_sha256':SHA,'scope':'Representative diagnostic poses, complete current triangle surface. Not dense motion clearance. Corrected conservative AABB includes coplanar proposals; true two-direction edge/triangle and coplanar polygon clipping; only shared-boundary-only events excluded.','poses':[]};baseline=None
for name,t in [('Rest',0),('Run',.2),('Walk',.3),('HandRanges',2.7),('HandRanges',6.85),('FingerProbe',7.1),('FingerProbe',1.7),('HandRanges',5.75),('HandRanges',8.4),('Walk',.72),('Run',.6)]:
 start=time.monotonic();v,n=m.pose(None if name=='Rest' else anims[name],t);pairs=conservative_aabb.proposals(v,face,mask,eps=C.EPS);events={};stats={};print(json.dumps({'started':name,'time':t,'broadphase_pairs':len(pairs)}),flush=True)
 for k in range(0,len(pairs),30000):
  ev,st=C.narrow(v,face,pairs[k:k+30000],mask);events.update(ev)
  for key,num in st.items():stats[key]=stats.get(key,0)+int(num)
 key=f'{name}-{t:.6f}';
 if baseline is None:baseline=events
 new={k:x for k,x in events.items() if k not in baseline};top=sorted((new or events).values(),key=lambda e:(e['coplanar_overlap_area_m2'],e['intersection_length_m']),reverse=True)[:30]
 for e in top:e['region_a']=region(e['face_a']);e['region_b']=region(e['face_b'])
 with gzip.open(out/(key+'-events.json.gz'),'wt') as f:json.dump(list(events.values()),f)
 (out/(key+'-top-witnesses.json')).write_text(json.dumps(top,indent=2)+'\n')
 row={'clip':name,'time':t,'stats':stats,'new_pair_ids_vs_rest':len(new),'maximum_new_intersection_segment_m':max([e['intersection_length_m'] for e in new.values()],default=0),'maximum_new_coplanar_area_m2':max([e['coplanar_overlap_area_m2'] for e in new.values()],default=0),'elapsed_s':time.monotonic()-start,'witnesses':key+'-top-witnesses.json'};summary['poses'].append(row);(out/'summary.json').write_text(json.dumps(summary,indent=2)+'\n');print(json.dumps(row),flush=True)
summary['candidate_hash_unchanged']=hashlib.sha256(P.read_bytes()).hexdigest()==SHA;(out/'summary.json').write_text(json.dumps(summary,indent=2)+'\n')
