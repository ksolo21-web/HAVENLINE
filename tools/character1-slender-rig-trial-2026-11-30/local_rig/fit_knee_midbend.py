#!/usr/bin/env python3
"""Test a standard half-angle knee support on the frozen source, without export."""
from pathlib import Path
import sys,json,hashlib,gzip
import numpy as np
from scipy.spatial.transform import Rotation as R
ROOT=Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'pipeline_tools'));sys.path.insert(0,str(ROOT/'pipeline_tools/deps'))
from render_glb import GLB
import triangle_collision as C
def smooth(x):x=np.clip(x,0,1);return x*x*(3-2*x)
candidate=ROOT/'local_rig/character1-slender-rig-v05.glb';out=ROOT/'evidence/rig_v05/knee_midbend_fit';out.mkdir(parents=True,exist_ok=True);frozen=hashlib.sha256(candidate.read_bytes()).hexdigest();m=GLB(candidate);names=[m.j['nodes'][j]['name'] for j in m.skin['joints']];ids={n:i for i,n in enumerate(names)};base=np.zeros((len(m.pos),len(names)));np.add.at(base,(np.arange(len(m.pos))[:,None],m.joints),m.weights);x,y,z=m.pos.T;anims={a['name']:i for i,a in enumerate(m.j['animations'])};reports=[]
for width in [.14,.18,.22]:
 dense=base.copy()
 for side,sg in [('L',1),('R',-1)]:
  a=smooth((-y-(.36-width))/width);b=smooth((-y-.36)/width);region=smooth((y+.65)/.07)*(1-smooth((y+.22)/.07))*smooth((sg*x-.025)/.04);new=np.zeros_like(dense);new[:,ids['UpperLeg.'+side]]=1-a;new[:,ids['KneeSupport.'+side]]=a*(1-b);new[:,ids['LowerLeg.'+side]]=a*b;dense=dense*(1-region[:,None])+new*region[:,None]
 ji=np.argsort(dense,axis=1)[:,-4:][:,::-1];ww=np.take_along_axis(dense,ji,axis=1);ww/=ww.sum(1,keepdims=True);changed=np.max(np.abs(dense-base),axis=1)>1e-7;affected=changed[m.faces].any(1);rows=[]
 for name,t in [('Run',.2),('Run',.6),('Walk',.3),('Walk',.72)]:
  g=m.globals(anims[name],t);jglob=g[m.skin['joints']].copy()
  for side in ['L','R']:
   upper=jglob[ids['UpperLeg.'+side]];lower=jglob[ids['LowerLeg.'+side]];half=R.from_matrix(upper[:3,:3].T@lower[:3,:3]);support=jglob[ids['KneeSupport.'+side]];support[:3,:3]=upper[:3,:3]@R.from_rotvec(.5*half.as_rotvec()).as_matrix();support[:3,3]=lower[:3,3]
  mats=jglob@m.ibm;blend=np.einsum('vk,vkij->vij',ww,mats[ji]);p=np.einsum('vij,vj->vi',blend[:,:3,:3],m.pos)+blend[:,:3,3];events,stats=C.scan(p,m.faces,affected);knee=[]
  for e in events.values():
   rest=m.pos[m.faces[[e['face_a'],e['face_b']]]];center=rest.mean(1)
   if np.all(center[:,1]<-.20):
    e['source_triangles']=rest.tolist();knee.append(e)
  top=sorted(knee,key=lambda e:(e['coplanar_overlap_area_m2'],e['intersection_length_m']),reverse=True)[:15];row={'clip':name,'time':t,'all_affected_events':len(events),'local_knee_events':len(knee),'top_knee_witnesses':top};rows.append(row);print(json.dumps({'half_blend_width':width,**{k:v for k,v in row.items() if k!='top_knee_witnesses'}}),flush=True)
  with gzip.open(out/f'width-{width}-{name}-{t:.6f}-events.json.gz','wt') as f:json.dump(list(events.values()),f)
 np.savez_compressed(out/f'weights-{width}.npz',joints=ji.astype(np.uint16),weights=ww.astype(np.float32));reports.append({'half_blend_width':width,'poses':rows});(out/'report.json').write_text(json.dumps({'candidate_sha256':frozen,'method':'Existing KneeSupport repurposed as half-angle support at actual knee center; no posterior translation; blended UpperLeg/MidKnee/LowerLeg along source Y with bounded leg-only envelope. Virtual fits only.','results':reports},indent=2)+'\n')
assert hashlib.sha256(candidate.read_bytes()).hexdigest()==frozen
