#!/usr/bin/env python3
"""Compare smooth cross-section limb fields against actual collision witnesses."""
from pathlib import Path
import sys,json,hashlib
import numpy as np
ROOT=Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'pipeline_tools/deps'));sys.path.insert(0,str(ROOT/'pipeline_tools'))
from render_glb import GLB
import triangle_collision as C
def smooth(x):x=np.clip(x,0,1);return x*x*(3-2*x)
candidate=ROOT/'local_rig/character1-slender-rig-v05.glb';out=ROOT/'evidence/rig_v05/limb_weight_fit';out.mkdir(parents=True,exist_ok=True);frozen=hashlib.sha256(candidate.read_bytes()).hexdigest();m=GLB(candidate);names=[m.j['nodes'][j]['name'] for j in m.skin['joints']];ids={n:i for i,n in enumerate(names)};base=np.zeros((len(m.pos),len(names)));np.add.at(base,(np.arange(len(m.pos))[:,None],m.joints),m.weights);x,y,z=m.pos.T
witnesses=json.loads((ROOT/'critic_evidence/rig_v04/collision_quick/frozen-physical-witnesses.json').read_text())['witnesses'];rows=[w for w in witnesses if w['region'] in ['arms/arms','legs_knees/legs_knees']]
rows += [{'clip':'Run','time':t,'region':'arms/arms','candidate_face_ids':f} for t in [.2,.6] for f in [[66226,70363],[68836,68859]]]
clips={a['name']:i for i,a in enumerate(m.j['animations'])};keys=sorted(set((w['clip'],w['time']) for w in rows));matrices={k:m.globals(clips[k[0]],k[1])[m.skin['joints']]@m.ibm for k in keys};mask=np.ones(len(m.faces),bool);results=[]
for aw in [0,.14,.18,.22]:
 for kw in [0,.20,.26,.32]:
    dense=base.copy()
    for side,sg in [('L',1),('R',-1)]:
        if aw:
            fraction=smooth((sg*x-(.435-aw/2))/aw);region=smooth((sg*x-.32)/.06)*(1-smooth((sg*x-.52)/.06))*smooth((y-.25)/.05);upper=ids['UpperArm.'+side];support=ids['SleeveSupport.'+side];lower=ids['Forearm.'+side];portion=np.divide(dense[:,support],dense[:,support]+dense[:,upper],out=np.zeros(len(x)),where=(dense[:,support]+dense[:,upper])>1e-8);new=np.zeros_like(dense);new[:,upper]=(1-fraction)*(1-portion);new[:,support]=(1-fraction)*portion;new[:,lower]=fraction;dense=dense*(1-region[:,None])+new*region[:,None]
        if kw:
            fraction=smooth((-.36+kw/2-y)/kw);region=smooth((y+.61)/.07)*(1-smooth((y+.22)/.06))*smooth((sg*x-.025)/.04);upper=ids['UpperLeg.'+side];lower=ids['LowerLeg.'+side];support=ids['KneeSupport.'+side];portion=np.divide(dense[:,support],dense[:,support]+dense[:,lower],out=np.zeros(len(x)),where=(dense[:,support]+dense[:,lower])>1e-8);new=np.zeros_like(dense);new[:,upper]=1-fraction;new[:,lower]=fraction*(1-portion);new[:,support]=fraction*portion;dense=dense*(1-region[:,None])+new*region[:,None]
    ji=np.argsort(dense,axis=1)[:,-4:][:,::-1];ww=np.take_along_axis(dense,ji,axis=1);ww/=ww.sum(1,keepdims=True);posed={};events=[]
    for key,mat in matrices.items():
        blend=np.einsum('vk,vkij->vij',ww,mat[ji]);posed[key]=np.einsum('vij,vj->vi',blend[:,:3,:3],m.pos)+blend[:,:3,3]
    for w in rows:
        pair=np.asarray(w['candidate_face_ids'],dtype=np.int64);ev,stats=C.narrow(posed[(w['clip'],w['time'])],m.faces,pair.reshape(1,2),mask)
        if ev:events.append({'clip':w['clip'],'time':w['time'],'face_ids':pair.tolist(),'events':list(ev.values())})
    result={'arm_width':aw,'knee_width':kw,'tested_pairs':len(rows),'remaining_intersections':len(events),'events':events};results.append(result);print(json.dumps({k:v for k,v in result.items() if k!='events'}),flush=True);np.savez_compressed(out/f'proposal-{aw}-{kw}.npz',joints=ji.astype(np.uint16),weights=ww.astype(np.float32))
assert hashlib.sha256(candidate.read_bytes()).hexdigest()==frozen
(out/'report.json').write_text(json.dumps({'candidate_sha256':frozen,'scope':'Builder-only virtual weight proposals. Preserved geometry, skeleton, motion and local support fractions. Recorded body pairs only; no whole-surface or full-cycle approval.','results':results},indent=2)+'\n')
