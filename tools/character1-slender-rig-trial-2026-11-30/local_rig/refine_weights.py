#!/usr/bin/env python3
"""Bound heat influence to source-specific anatomical regions before 4-weight export.

Automatic heat assigned shoulder influences to the tall fur hood. Truncating that
broad field to four bones caused discontinuous hood deformation. This operation
uses the measured rest anatomy to prevent those remote influences; it never
changes a source vertex, triangle, UV, texture, normal or rest pose.
"""
import json,sys
from pathlib import Path
import numpy as np

def smooth(x):
    x=np.clip(x,0,1);return x*x*(3-2*x)

out=Path(sys.argv[1]);rig=json.loads((out/'rig.json').read_text());names=[j['name'] for j in rig['joints']];ids={n:i for i,n in enumerate(names)}
mesh=np.load(out/'bind_mesh.npz');p=mesh['original_positions'];inv=mesh['original_to_unique'];h=np.load(out/'heat_weights_dense.npz');dense=h['weights'][np.maximum(inv,0)].copy();unused=inv<0;dense[unused]=0;dense[unused,ids['Hips']]=1
before=dense.copy();x,y,z=p.T;ax=np.abs(x)
torso=[ids[n] for n in ['Hips','Spine','Chest','UpperChest','Neck','Head']]
for side,sg in [('L',1),('R',-1)]:
    arm=[i for i,n in enumerate(names) if n.endswith('.'+side) and (n.startswith(('Clavicle','UpperArm','Forearm','Hand','Index','Middle','Ring','Little','Thumb')))]
    # A smooth exclusion around the shoulder/hood boundary. The selected source
    # has no sleeve above Y=.56 and no arm inside |X|=.16 at collar height.
    collar_height=smooth((y-.50)/.065)*(1-smooth((np.abs(x)-.25)/.05))
    strength=(1-collar_height)*smooth((sg*x-.14)/.13)
    removed=dense[:,arm]*(1-strength[:,None]);dense[:,arm]-=removed;dense[:,ids['UpperChest']]+=removed.sum(1)
    region=(sg*x>.28)&(y>.20)&(~unused)
    nonarm=[i for i in range(len(names)) if i not in arm]
    collapsed=dense[np.ix_(region,nonarm)].sum(1);dense[np.ix_(region,nonarm)]=0;dense[region,ids['Clavicle.'+side]]+=collapsed
    # Pants/boots belong to their own leg. Torso/other-side diffusion is mapped
    # to the pelvis so leg movement cannot drag a remote garment surface.
    leg=[ids[n+'.'+side] for n in ['UpperLeg','LowerLeg','Foot','Toe']]+[ids['Hips']]
    region_strength=smooth((-.10-y)/.10)*smooth((sg*x-.025)/.055)*(~unused)
    other=[i for i in range(len(names)) if i not in leg]
    removed=dense[:,other]*region_strength[:,None];dense[:,other]-=removed;dense[:,ids['Hips']]+=removed.sum(1)
# Lower torso ancestors share the pelvis motion here; collapse their diffuse
# heat contribution continuously so top-four selection does not split crotch
# or belt triangles between near-equal remote torso influences.
lower_strength=1-smooth((y-.08)/.12)
remote=[ids[n] for n in ['Spine','Chest','UpperChest','Neck','Head']]
removed=dense[:,remote]*lower_strength[:,None];dense[:,remote]-=removed;dense[:,ids['Hips']]+=removed.sum(1)
# The coat above the hip is attached to the pelvis, not the proximal thigh.
# Let the low hem respond smoothly while removing the anatomically impossible
# thigh-driven fold that the first automatic bind produced above the belt.
leg_support=1-smooth((y+.20)/.28)
front_hem=smooth((z-.04)/.10)*.25*smooth((.08-y)/.18)
leg_support=np.clip(leg_support+front_hem,0,1)
leg_indices=[ids[n+'.'+s] for s in ['L','R'] for n in ['UpperLeg','LowerLeg','Foot','Toe']]
removed=dense[:,leg_indices]*(1-leg_support[:,None]);dense[:,leg_indices]-=removed;dense[:,ids['Hips']]+=removed.sum(1)
# At the axilla, several almost-equal torso weights displaced the arm influence
# during four-weight truncation. Consolidate those torso supports before export,
# keeping the arm contribution continuous across adjacent chest vertices.
for side,sg in [('L',1),('R',-1)]:
    region=smooth((sg*x-.12)/.04)*(1-smooth((sg*x-.30)/.05))*smooth((y-.24)/.06)*(1-smooth((y-.53)/.05))
    group=torso+[ids['Clavicle.'+side]]
    moved=dense[:,group]*region[:,None];dense[:,group]-=moved;dense[:,ids['UpperChest']]+=moved.sum(1)

if 'SleeveSupport.L' in ids:
    for side,sg in [('L',1),('R',-1)]:
        xx=sg*x
        sleeve=smooth((xx-.21)/.07)*(1-smooth((xx-.41)/.08))*smooth((y-.30)/.07)*(1-smooth((y-.43)/.05))
        mass=dense[:,ids['UpperArm.'+side]]*sleeve;dense[:,ids['UpperArm.'+side]]-=mass;dense[:,ids['SleeveSupport.'+side]]+=mass
        knee=smooth((y+.47)/.07)*(1-smooth((y+.32)/.07))*(1-smooth((z+.04)/.06))*(sg*x>0)
        mass=dense[:,ids['LowerLeg.'+side]]*knee;dense[:,ids['LowerLeg.'+side]]-=mass;dense[:,ids['KneeSupport.'+side]]+=mass
        thumb=rig['joints'][ids['Thumb1.'+side]];origin=np.array(thumb['rest_translation']);axis=np.array(rig['joints'][ids['Thumb2.'+side]]['rest_translation'])-origin;axis/=np.linalg.norm(axis);u=(p-origin)@axis
        support=smooth((u+.005)/.02)*(1-smooth((u-.035)/.035))*(1-smooth((y-.422)/.025))
        mass=dense[:,ids['Thumb1.'+side]]*support;dense[:,ids['Thumb1.'+side]]-=mass;dense[:,ids['ThumbSupport.'+side]]+=mass
    # The garment modeler supplies the exact source-fitted smooth coat mask.
    garment_path=out/'garment-mask.npz'
    if not garment_path.exists():raise RuntimeError('Corrective rig requires a reviewed source-fitted garment-mask.npz')
    garment=np.load(garment_path)
    if np.array_equal(garment['positions'],mesh['positions']):
        amount=garment['control_weight'][np.maximum(inv,0)].astype(float);amount[unused]=0
    else:
        assert np.array_equal(garment['positions'],p),'Garment mask row order differs';amount=garment['control_weight'].astype(float)
    assert np.isfinite(amount).all() and amount.min()>=0 and amount.max()<=1
    dense*=1-amount[:,None];left=smooth((x+.06)/.12);front=smooth((z+.03)/.10)
    for side,sidew in [('L',left),('R',1-left)]:
        dense[:,ids['FrontHem.'+side]]+=amount*sidew*front
        dense[:,ids['BackHem.'+side]]+=amount*sidew*(1-front)
dense/=dense.sum(1,keepdims=True)
indices=np.argsort(dense,axis=1)[:,-4:][:,::-1];w=np.take_along_axis(dense,indices,axis=1);discard=1-w.sum(1);w/=w.sum(1,keepdims=True)
np.savez_compressed(out/'weights.npz',joints=indices.astype(np.uint16),weights=w.astype(np.float32))
np.savez_compressed(out/'refined_dense_weights.npz',weights=dense)
report={'method':'Source-specific body heat support and digit field preservation; four influences normalized after filtering','source_sha256':rig['source_sha256'],'changed_rows':int(np.count_nonzero(np.max(np.abs(dense-before),axis=1)>1e-8)),'max_discarded_weight':float(discard.max()),'p99_discarded_weight':float(np.quantile(discard,.99)),'geometry_or_attributes_changed':False,'quality_status':'REQUIRES_DEFORMATION_REVIEW'}
(out/'weight-refinement-report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report))
