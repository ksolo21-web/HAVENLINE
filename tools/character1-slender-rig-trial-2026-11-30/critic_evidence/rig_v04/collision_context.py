from pathlib import Path
import sys,json,gzip,collections
import numpy as np
H=Path(__file__).resolve().parent;R=H.parents[1];sys.path.insert(0,str(R/'pipeline_tools/deps'));from render_glb import GLB
m=GLB(R/'local_rig/character1-slender-rig-v04.glb');F=m.faces;ids={a['name']:i for i,a in enumerate(m.j['animations'])};rest=m.pose()[0];P=H/'collision_quick'
with gzip.open(P/'Rest-0.000000-events.json.gz','rt') as f:base={(x['face_a'],x['face_b']) for x in json.load(f)}
def region(fi):
 p=m.pos[F[fi]].mean(0);x,y,z=p
 if abs(x)>.64 and y>.32:return 'hands'
 if abs(x)>.32 and y>.05:return 'arms'
 if y>.59:return 'head_neck'
 if y>-.14:return 'torso_hip'
 if y>-.62:return 'legs_knees'
 return 'boots'
def signed(v,fa,fb):
 a,b=v[F[fa]],v[F[fb]];na=np.cross(a[1]-a[0],a[2]-a[0]);na/=np.linalg.norm(na);nb=np.cross(b[1]-b[0],b[2]-b[0]);nb/=np.linalg.norm(nb)
 return {'a_vertex_distances_to_b_plane':((a-b[0])@nb).tolist(),'b_vertex_distances_to_a_plane':((b-a[0])@na).tolist()}
result=[]
for name,t in [('Run',.2),('Walk',.3),('HandRanges',2.7),('HandRanges',6.85),('FingerProbe',7.1),('FingerProbe',1.7),('HandRanges',5.75),('HandRanges',8.4),('Walk',.72),('Run',.6)]:
 key=f'{name}-{t:.6f}'
 with gzip.open(P/(key+'-events.json.gz'),'rt') as f:events=json.load(f)
 fresh=[e for e in events if (e['face_a'],e['face_b']) not in base];groups=collections.defaultdict(list)
 for e in fresh:groups['/'.join(sorted([region(e['face_a']),region(e['face_b'])]))].append(e)
 v,n=m.pose(ids[name],t);rows=[]
 for g,events in groups.items():
  top=sorted(events,key=lambda e:e['intersection_length_m'],reverse=True)[:3]
  for e in top:
   e['candidate_signed_planes_m']=signed(v,e['face_a'],e['face_b']);e['rest_signed_planes_m']=signed(rest,e['face_a'],e['face_b']);e['source_centroid_a']=m.pos[F[e['face_a']]].mean(0).tolist();e['source_centroid_b']=m.pos[F[e['face_b']]].mean(0).tolist()
  rows.append({'region':g,'event_count':len(events),'kinds':dict(collections.Counter(e['kind'] for e in events)),'top_witnesses':top})
 result.append({'clip':name,'time':t,'regions':rows})
(P/'physical-context.json').write_text(json.dumps({'candidate_sha256':'ad5cdacb3a54f4f3d52ed9a37ffc5a2e6910e4a2fd974f460a2fe7239613c77b','method':'True new pair events vs same-topology candidate rest, grouped by original surface position. Signed plane distances are local geometric context, not an exact volume penetration depth. Pair identity does not itself classify artistic acceptability.','poses':result},indent=2)+'\n')
for r in result:
 print(r['clip'],r['time'],[(g['region'],g['event_count'],g['kinds'],[(e['face_a'],e['face_b'],e['intersection_length_m']) for e in g['top_witnesses']]) for g in r['regions']])
