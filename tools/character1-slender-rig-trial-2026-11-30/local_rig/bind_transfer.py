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
names=[j['name'] for j in rig['joints']];assert names==[j['name'] for j in oldrig['joints']];ids={n:i for i,n in enumerate(names)};rest=np.array([j['rest_translation'] for j in rig['joints']])
data=np.load(out/'bind_mesh.npz');p=data['positions'];inv=data['original_to_unique'];old=np.load(base/'heat_weights_dense.npz');tree=cKDTree(old['positions']);dist,near=tree.query(p,k=3)
alpha=1/np.maximum(dist,1e-10)**2;alpha/=alpha.sum(1,keepdims=True);dense=np.sum(old['weights'][near]*alpha[:,:,None],axis=1);exact=dist[:,0]<1e-10;dense[exact]=old['weights'][near[exact,0]]
hands=json.loads((out.parents[1]/'evidence/anatomy_fit/hand-landmarks-and-webs.json').read_text())['hands']
for side,sg in [('L',1),('R',-1)]:
    mask=(sg*p[:,0]>.66)&(p[:,1]>.30)&(p[:,1]<.57);ix=np.flatnonzero(mask);pp=p[ix];xx=sg*pp[:,0];yy=pp[:,1];zz=pp[:,2]
    digits=hands[side]['digits'];field=np.zeros((len(ix),len(names)))
    # Adjacent fingers share a natural proximal palm web. Distal to the rounded
    # slots, each closed finger surface has its own chain, without neighbor bones.
    four=['index','middle','ring','little'];centers=np.array([digits[d]['joints']['MCP']['position'][2] for d in four]);zdist=np.abs(zz[:,None]-centers)
    soft=np.exp(-(zdist/.015)**2);soft/=soft.sum(1,keepdims=True);hard=np.eye(4)[zdist.argmin(1)]
    hard_amount=smooth((xx-.745)/.014);mix=soft*(1-hard_amount[:,None])+hard*hard_amount[:,None]
    # Thumb base lies forward and palmward of the four finger row.
    thumb=digits['thumb']['joints'];tc=np.array(thumb['CMC']['position']);tip=np.array(thumb['tip']['position']);axis=tip-tc;axis/=np.linalg.norm(axis);u=(pp-tc)@axis
    thumb_support=smooth((u+.015)/.040)*smooth((zz-(.010+.10*(xx-.70)))/.025)*(1-smooth((yy-.438)/.025))*(1-smooth((xx-.773)/.015))
    for fi,digit in enumerate(four):
        chain=digits[digit]['joints'];mcp=sg*chain['MCP']['position'][0];pip=sg*chain['PIP']['position'][0];dip=sg*chain['DIP']['position'][0]
        support=smooth((xx-mcp+.024)/.045)*(1-thumb_support)*mix[:,fi]
        b=smooth((xx-pip+.014)/.028);c=smooth((xx-dip+.012)/.024)
        for k,values in enumerate([1-b,b*(1-c),b*c],1):field[:,ids[digit.capitalize()+str(k)+'.'+side]]+=support*values
    mt=(np.array(thumb['MCP']['position'])-tc)@axis;ip=(np.array(thumb['IP']['position'])-tc)@axis;b=smooth((u-mt+.014)/.028);c=smooth((u-ip+.011)/.022)
    for k,values in enumerate([1-b,b*(1-c),b*c],1):field[:,ids[f'Thumb{k}.{side}']]=thumb_support*values
    field[:,ids['Hand.'+side]]=np.maximum(0,1-field.sum(1));field/=field.sum(1,keepdims=True)
    blend=smooth((xx-.66)/.045);dense[ix]=dense[ix]*(1-blend[:,None])+field*blend[:,None]
dense/=dense.sum(1,keepdims=True);indices=np.argsort(dense,axis=1)[:,-4:][:,::-1];w=np.take_along_axis(dense,indices,axis=1);discard=1-w.sum(1);w/=w.sum(1,keepdims=True)
safe=np.maximum(inv,0);fulli=indices[safe].astype(np.uint16);fullw=w[safe].astype(np.float32);unused=inv<0;fulli[unused]=ids['Hips'];fullw[unused]=[1,0,0,0]
np.savez_compressed(out/'heat_weights_dense.npz',weights=dense,positions=p,original_to_unique=inv)
np.savez_compressed(out/'weights.npz',joints=fulli,weights=fullw)
report={'method':'Exact original body heat transfer plus measured digit-specific weighting on repaired hands; no geometry change','new_global_heat_solve':'FAILED, not used','source_sha256':rig['source_sha256'],'original_meshy_source_sha256':oldrig['source_sha256'],'referenced_unique_vertices':len(p),'exact_position_transfer_vertices':int(exact.sum()),'new_position_vertices_with_hand_fit':int((~exact).sum()),'unbound_referenced_vertices':int(np.count_nonzero(dense.sum(1)<.999999)),'unused_rows_assigned_hips':int(unused.sum()),'max_discarded_weight':float(discard.max()),'hand_field_start_outward_x':.66,'hand_field_full_outward_x':.705,'quality_status':'REQUIRES_ACTUAL_MOTION_REVIEW'}
(out/'bind-report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report))
