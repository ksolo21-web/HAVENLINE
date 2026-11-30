#!/usr/bin/env python3
"""Transfer verified body heat weights; fit independent digit weights on repaired hands.

The repaired mesh's very thin source-derived triangles make Blender's global
heat solve fail. Geometry is not altered to work around that. The unchanged
body receives its exact original heat field; new hand rows get a source-specific
anatomical field evaluated on exact welded positions. Duplicate UV rows share
one field, including new sidewall seams.
"""
import json,sys
from pathlib import Path
import numpy as np
from scipy.spatial import cKDTree

def smooth(x):
    x=np.clip(x,0,1);return x*x*(3-2*x)

out=Path(sys.argv[1]);base=Path(sys.argv[2]);rig=json.loads((out/'rig.json').read_text());oldrig=json.loads((base/'rig.json').read_text())
assert rig['original_meshy_source_sha256']==oldrig['source_sha256']
names=[j['name'] for j in rig['joints']];old_names=[j['name'] for j in oldrig['joints']];assert names[:len(old_names)]==old_names;ids={n:i for i,n in enumerate(names)};rest=np.array([j['rest_translation'] for j in rig['joints']])
data=np.load(out/'bind_mesh.npz');p=data['positions'];inv=data['original_to_unique'];old=np.load(base/'heat_weights_dense.npz');tree=cKDTree(old['positions']);dist,near=tree.query(p,k=3)
alpha=1/np.maximum(dist,1e-10)**2;alpha/=alpha.sum(1,keepdims=True);dense=np.sum(old['weights'][near]*alpha[:,:,None],axis=1);exact=dist[:,0]<1e-10;dense[exact]=old['weights'][near[exact,0]]
dense=np.pad(dense,((0,0),(0,len(names)-dense.shape[1])))
hands=json.loads((out.parents[1]/'evidence/anatomy_fit/hand-landmarks-and-webs.json').read_text())['hands']
ownership_path=Path(sys.argv[3]);topology=np.load(ownership_path)
assert np.array_equal(topology['positions'],p), 'Ownership and bind welded order differ'
assert np.array_equal(topology['original_to_unique'],inv), 'Ownership and original row mapping differ'
fractions=topology['digit_weights'].astype(float);domain=topology['hand_domain_mask'];remaining=topology['remaining_hand_weight'].astype(float)
assert np.max(np.abs(fractions.sum(1)+remaining-1))<2e-6
field=np.zeros_like(dense)
for column,label in enumerate(topology['digit_names']):
    word,digit=str(label).split('.');side='L' if word=='left' else 'R';sg=1 if side=='L' else -1
    chain=hands[side]['digits'][digit]['joints'];support=fractions[:,column]
    if digit=='thumb':
        tc=np.array(chain['CMC']['position']);axis=np.array(chain['tip']['position'])-tc;axis/=np.linalg.norm(axis);u=(p-tc)@axis
        mt=(np.array(chain['MCP']['position'])-tc)@axis;ip=(np.array(chain['IP']['position'])-tc)@axis
        b=smooth((u-mt+.014)/.028);c=smooth((u-ip+.011)/.022)
    else:
        xx=sg*p[:,0];pip=sg*chain['PIP']['position'][0];dip=sg*chain['DIP']['position'][0]
        b=smooth((xx-pip+.014)/.028);c=smooth((xx-dip+.012)/.024)
    for k,values in enumerate([1-b,b*(1-c),b*c],1):field[:,ids[digit.capitalize()+str(k)+'.'+side]]+=support*values
for side,sg in [('L',1),('R',-1)]:
    mask=domain&(topology['domain_side']==sg);ix=np.flatnonzero(mask);xx=sg*p[ix,0]
    # Keep the verified wrist binding, then smoothly give the proximal palm to
    # Hand. Digit fractions already include their common activation envelope.
    wrist=dense[np.ix_(ix,[ids['Forearm.'+side],ids['Hand.'+side]])].copy()
    wrist/=np.maximum(wrist.sum(1,keepdims=True),1e-15)
    blend=smooth((xx-.66)/.045);wrist[:,0]*=(1-blend);wrist[:,1]=1-wrist[:,0]
    field[ix,ids['Forearm.'+side]]+=remaining[ix]*wrist[:,0]
    field[ix,ids['Hand.'+side]]+=remaining[ix]*wrist[:,1]
    dense[ix]=field[ix]
    # Eliminate remote heat leakage from finger tracks into the unchanged body.
    finger_ids=[ids[d.capitalize()+str(k)+'.'+side] for d in ['index','middle','ring','little','thumb'] for k in [1,2,3]]
    outside=~domain;leak=dense[np.ix_(outside,finger_ids)].sum(1);dense[np.ix_(outside,finger_ids)]=0;dense[outside,ids['Forearm.'+side]]+=leak
dense/=dense.sum(1,keepdims=True);indices=np.argsort(dense,axis=1)[:,-4:][:,::-1];w=np.take_along_axis(dense,indices,axis=1);discard=1-w.sum(1);w/=w.sum(1,keepdims=True)
safe=np.maximum(inv,0);fulli=indices[safe].astype(np.uint16);fullw=w[safe].astype(np.float32);unused=inv<0;fulli[unused]=ids['Hips'];fullw[unused]=[1,0,0,0]
np.savez_compressed(out/'heat_weights_dense.npz',weights=dense,positions=p,original_to_unique=inv)
np.savez_compressed(out/'weights.npz',joints=fulli,weights=fullw)
report={'method':'Exact original body heat transfer plus measured digit-specific weighting on repaired hands; no geometry change','new_global_heat_solve':'NOT_USED; prior repaired-v01 heat attempt failed','source_sha256':rig['source_sha256'],'original_meshy_source_sha256':oldrig['source_sha256'],'referenced_unique_vertices':len(p),'exact_position_transfer_vertices':int(exact.sum()),'new_position_vertices_with_hand_fit':int((~exact).sum()),'unbound_referenced_vertices':int(np.count_nonzero(dense.sum(1)<.999999)),'unused_rows_assigned_hips':int(unused.sum()),'max_discarded_weight':float(discard.max()),'ownership_map':str(ownership_path),'ownership_method':'Topology distal cores and continuous graph field; total digit activation applied exactly once','quality_status':'REQUIRES_ACTUAL_MOTION_REVIEW'}
(out/'bind-report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report))
