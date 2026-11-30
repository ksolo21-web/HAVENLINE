#!/usr/bin/env python3
"""Bounded thumb-web weight experiments on a frozen rig, without overwriting it."""
from pathlib import Path
import sys,json,hashlib,itertools
import numpy as np
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'pipeline_tools/deps'));sys.path.insert(0,str(ROOT/'pipeline_tools'))
from render_glb import GLB
import triangle_collision as C

def smooth(x):x=np.clip(x,0,1);return x*x*(3-2*x)
def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()

candidate=ROOT/'local_rig/character1-slender-rig-v05.glb';out=ROOT/'evidence/rig_v05/thumb_weight_fit';out.mkdir(parents=True,exist_ok=True);frozen=sha(candidate)
m=GLB(candidate);names=[m.j['nodes'][j]['name'] for j in m.skin['joints']];ids={n:i for i,n in enumerate(names)};base=np.zeros((len(m.pos),len(names)));np.add.at(base,(np.arange(len(m.pos))[:,None],m.joints),m.weights)
witnesses=json.loads((ROOT/'critic_evidence/rig_v04/collision_quick/frozen-physical-witnesses.json').read_text())['witnesses'];rows=[w for w in witnesses if w['clip']=='HandRanges' and any('thumb' in names[j].lower() for f in w['candidate_face_ids'] for v in m.faces[f] for j,wgt in zip(m.joints[v],m.weights[v]) if wgt>.1)]
clips={a['name']:i for i,a in enumerate(m.j['animations'])};keys=sorted(set((w['clip'],w['time']) for w in rows));matrices={k:m.globals(clips[k[0]],k[1])[m.skin['joints']]@m.ibm for k in keys};mask=np.ones(len(m.faces),bool)
results=[]
for low,high,remove_helper in [(0.,.00001,False),(.25,.9,False),(.4,.95,False),(.5,.95,False),(.6,.98,False),(.7,.99,False),(.5,.95,True),(.7,.99,True)]:
    dense=base.copy()
    for side in ['L','R']:
        chain=[ids['Thumb'+str(k)+'.'+side] for k in [1,2,3]];helper=ids['ThumbSupport.'+side];total=dense[:,chain].sum(1)+dense[:,helper];gate=smooth((total-low)/(high-low))
        if remove_helper:dense[:,chain[0]]+=dense[:,helper];dense[:,helper]=0
        moved=dense[:,chain[1:]]*(1-gate[:,None]);dense[:,chain[1:]]-=moved;dense[:,chain[0]]+=moved.sum(1)
    ji=np.argsort(dense,axis=1)[:,-4:][:,::-1];ww=np.take_along_axis(dense,ji,axis=1);ww/=ww.sum(1,keepdims=True);posed={};events=[]
    for key,mat in matrices.items():
        blend=np.einsum('vk,vkij->vij',ww,mat[ji]);posed[key]=np.einsum('vij,vj->vi',blend[:,:3,:3],m.pos)+blend[:,:3,3]
    for w in rows:
        pair=np.asarray(w['candidate_face_ids'],dtype=np.int64);ev,stats=C.narrow(posed[(w['clip'],w['time'])],m.faces,pair.reshape(1,2),mask)
        if ev:events.append({'clip':w['clip'],'time':w['time'],'face_ids':pair.tolist(),'events':list(ev.values())})
    result={'low':low,'high':high,'remove_helper':remove_helper,'tested_pairs':len(rows),'remaining_intersections':len(events),'events':events};results.append(result);print(json.dumps({k:v for k,v in result.items() if k!='events'}),flush=True)
    np.savez_compressed(out/f'proposal-{low}-{high}-{int(remove_helper)}.npz',joints=ji.astype(np.uint16),weights=ww.astype(np.float32))
assert sha(candidate)==frozen
(out/'report.json').write_text(json.dumps({'candidate_sha256':frozen,'scope':'Builder weight experiments; fixed current hand diagnostic poses and recorded thumb pairs only. No approval and no exported replacement. Digit total support unchanged; mixed thumb/palm web distal flex redistributed to its own CMC joint.','results':results},indent=2)+'\n')
