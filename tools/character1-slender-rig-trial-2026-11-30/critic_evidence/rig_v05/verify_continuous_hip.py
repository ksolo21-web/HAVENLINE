"""Independent packed-byte and representative-surface audit of hip proposal."""
from pathlib import Path
import hashlib
import json
import gzip
import sys
import numpy as np
from verify_moderate_run import Evaluator, ROOT, HERE

sys.path.insert(0,str(ROOT/'pipeline_tools'))
import triangle_collision as C

OUT=HERE/'continuous_hip_review';OUT.mkdir(exist_ok=True)
source=ROOT/'evidence/rig_v05/continuous_hip_field'
path=source/'weights.npz'
digest=hashlib.sha256(path.read_bytes()).hexdigest()
assert digest=='ff0bb995b6da7f0c57cf249c29f905edf315a77cdb962efe1e85ac48fcc621a2'
e=Evaluator();m=e.model;w=np.load(path)
n=len(m.pos);nb=len(e.jointnodes)
def dense(joints,weights):
    result=np.zeros((n,nb),float)
    np.add.at(result,(np.arange(n)[:,None],joints),weights)
    return result
base=dense(e.joints,e.weights);new=dense(w['joints'],w['weights'])
delta=np.max(abs(new-base),axis=1);changed=delta>0
region=w['region'];affected=changed[m.faces].any(1)
region_faces=region[m.faces].any(1)
group=[i for i,node in enumerate(e.jointnodes) if m.j['nodes'][node].get('name') in ['Hips','Spine','Chest','UpperChest','UpperLeg.L','UpperLeg.R','FrontHem.L','FrontHem.R','BackHem.L','BackHem.R']]
other=np.setdiff1d(np.arange(nb),group)
expected_region=(m.pos[:,1]>-.24)&(m.pos[:,1]<.14)&(abs(m.pos[:,0])<.32)
assert np.array_equal(region,expected_region)
assert np.all(w['weights']>=0) and np.all(np.isfinite(w['weights']))
edges=np.unique(np.sort(np.concatenate([m.faces[region_faces][:,[0,1]],m.faces[region_faces][:,[1,2]],m.faces[region_faces][:,[2,0]]]),axis=1),axis=0)
restlen=np.linalg.norm(m.pos[edges[:,0]].astype(float)-m.pos[edges[:,1]].astype(float),axis=1)
rows=[]
report={'status':'SCOPED_INDEPENDENT_REVIEW_NOT_RELEASE_APPROVAL','weights_sha256':digest,'motion_keys_sha256':'a7efbe3a3fa09a6d5411253ae57ae95a9bedfc7db197f5a74283ecb36a3cf920','base_glb_sha256':'52898b634f51a273c98962fef30e7dfc6099b4b64e40ce1ab7eb697cd67bc838','geometry_source':'Frozen v05 exact arrays; this NPZ only contains joints, weights and a region mask. No geometry mutation.','region_match':True,'changed_semantic_rows':int(changed.sum()),'substantive_region_changed_rows':int((changed&region).sum()),'outside_region_changed_rows':int((changed&~region).sum()),'maximum_outside_region_weight_change':float(delta[~region].max()),'affected_faces_including_rounding':int(affected.sum()),'declared_region_faces':int(region_faces.sum()),'maximum_nonhip_group_weight_delta_inside_region':float(abs(new[region][:,other]-base[region][:,other]).max()),'maximum_weight_sum_error':float(abs(w['weights'].astype(float).sum(1)-1).max()),'poses':rows,'actual_focus_views_inspected':['Run0.20 front','Run0.20 left','Run0.20 rear','Run0.20 right','Run0.60 front','Run0.60 left','Run0.60 rear','Run0.60 right'],'visual_finding':'Orange hem remains continuous in these eight focus views; no visible tearing or gross pinching at either side. This is not full-cycle or full-PBR approval.','range_limitation':'Old high-thigh Run is still rejected. Source geometry connectivity is retained; observed improvement with a shared coordinate field is not proof of universal range clearance.'}
for time in [.2,.6]:
    posed=e.posed(e.world('Run',time),joints=w['joints'],weights=w['weights'].astype(float))
    events,stats=C.scan(posed,m.faces,affected)
    old=np.load(source/f'Run-{time:.6f}-posed.npz')['positions']
    length=np.linalg.norm(posed[edges[:,0]]-posed[edges[:,1]],axis=1)
    valid=restlen>=.001
    eligible=np.flatnonzero(valid);imin=eligible[np.argmin(length[valid]/restlen[valid])];imax=eligible[np.argmax(length[valid]/restlen[valid])]
    event_regions=[v for v in events.values() if region_faces[v['face_a']] or region_faces[v['face_b']]]
    row={'time_s':time,'frozen_packed_surface_max_difference_from_builder_prepack_array_m':float(np.linalg.norm(posed-old,axis=1).max()),'actual_event_count':len(events),'events_in_declared_hip_region':len(event_regions),'stats':stats,'edges_at_least_1mm':{'minimum_ratio':float(length[imin]/restlen[imin]),'minimum_edge':edges[imin].tolist(),'minimum_rest_length_m':float(restlen[imin]),'minimum_posed_length_m':float(length[imin]),'maximum_ratio':float(length[imax]/restlen[imax]),'maximum_edge':edges[imax].tolist(),'maximum_rest_length_m':float(restlen[imax]),'maximum_posed_length_m':float(length[imax])}}
    rows.append(row)
    with gzip.open(OUT/f'Run-{time:.3f}-events.json.gz','wt') as stream:json.dump(list(events.values()),stream)
    (OUT/'independent-report.json').write_text(json.dumps(report,indent=2)+'\n')
    print(json.dumps(row),flush=True)
