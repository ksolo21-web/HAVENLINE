"""Independent exact-scope v06→v07 body evidence transfer test."""
from pathlib import Path
import hashlib,json,sys
import numpy as np
HERE=Path(__file__).resolve().parent;ROOT=HERE.parents[1]
sys.path.insert(0,str(ROOT/'pipeline_tools/deps'))
from render_glb import GLB
before=ROOT/'local_rig/character1-slender-body-trial-v06.glb';after=ROOT/'local_rig/character1-slender-rig-v07.glb'
bsha='c7b0a9d3aeeb397cbc3ca3cc259523a9e762bde6a59491da4b75e71fcea910a8';asha='7b3f2a76b1a203133c0ef8a2d7bc978851c294c363c5781c4f6b5a6a3c72a61f'
assert hashlib.sha256(before.read_bytes()).hexdigest()==bsha and hashlib.sha256(after.read_bytes()).hexdigest()==asha
b=GLB(before);a=GLB(after)
overlay=np.load(ROOT/'evidence/rig_v05/functional_thumb_opposition/integration_hand_mcp_v03/hand_weights_overlay.npz');excluded=overlay['accessor_row_mask'];used=np.unique(a.faces);body=used[~excluded[used]]
face_mask=~excluded[a.faces].any(1)
geometry={k:bool(np.array_equal(getattr(b,k),getattr(a,k)))for k in ['pos','norm','uv','faces']};assert all(geometry.values())
names=[];indices=[];parents=[]
for m in [b,a]:
    nn=[n.get('name')for n in m.j['nodes']];names.append(np.array([nn[j]for j in m.skin['joints']]))
    indices.append({n:i for i,n in enumerate(nn)})
    parents.append({nn[c]:nn[i]for i,n in enumerate(m.j['nodes'])for c in n.get('children',[])})
assert np.array_equal(b.weights[body],a.weights[body])
bn=names[0][b.joints[body]];an=names[1][a.joints[body]];assert np.array_equal(bn[b.weights[body]>0],an[a.weights[body]>0])
influence=set(bn[b.weights[body]>0]);ancestor=set(influence)
for name in list(influence):
    while name in parents[0]:name=parents[0][name];ancestor.add(name)
for name in ancestor:
    assert parents[0].get(name)==parents[1].get(name)
    for key,default in [('translation',[0,0,0]),('rotation',[0,0,0,1]),('scale',[1,1,1]),('matrix',None)]:
        assert b.j['nodes'][indices[0][name]].get(key,default)==a.j['nodes'][indices[1][name]].get(key,default)
for name in influence:
    assert np.array_equal(b.ibm[np.where(names[0]==name)[0][0]],a.ibm[np.where(names[1]==name)[0][0]])
def channels(m,clip):
    ai=next(i for i,x in enumerate(m.j['animations'])if x['name']==clip);animation=m.j['animations'][ai];out={}
    for c in animation['channels']:
        name=m.j['nodes'][c['target']['node']].get('name')
        if name not in ancestor:continue
        s=animation['samplers'][c['sampler']];out[(name,c['target']['path'])]=(s.get('interpolation','LINEAR'),m.acc(s['input']),m.acc(s['output']))
    return ai,out
checks=[]
for clip in ['Walk','WalkForward','Run','RunForward','DeepKneeProbe']:
    bi,bc=channels(b,clip);ai,ac=channels(a,clip);assert set(bc)==set(ac)
    for key in bc:
        assert bc[key][0]==ac[key][0] and np.array_equal(bc[key][1],ac[key][1]) and np.array_equal(bc[key][2],ac[key][2])
    poses=[]
    for phase in [0,.173,.5,.861,1]:
        t=a.duration(ai)*phase;bp,bn_=b.pose(bi,t);ap,an_=a.pose(ai,t)
        pd=float(np.max(np.abs(bp[body]-ap[body])));nd=float(np.max(np.abs(bn_[body]-an_[body])));assert pd==0 and nd==0
        poses.append({'time_s':t,'max_position_difference_m':pd,'max_normal_difference':nd})
    checks.append({'clip':clip,'body_ancestor_channels_exact':len(bc),'direct_pose_comparisons':poses})
result={'status':'PASS_EXACT_BODY_EVIDENCE_TRANSFER_ONLY','before_sha256':bsha,'after_sha256':asha,'geometry_arrays_exact':geometry,'excluded_hand_accessor_rows':int(excluded.sum()),'body_referenced_rows':len(body),'whole_body_triangles':int(face_mask.sum()),'hand_touching_triangles_excluded':int((~face_mask).sum()),'body_packed_weights_named_joints_inverse_binds_rest_and_ancestor_channels_exact':True,'body_influencing_joints':sorted(influence),'clips':checks,'direct_full_body_pose_comparisons':25,'transfer_scope':'v06 body-only same-face/time motion, floor, knee, coat, axilla and boot witnesses. The13,179 hand-touching faces and all interactions involving them require fresh v07 evidence. Native shading and transitions are separate.','v06_review_sha256':hashlib.sha256((ROOT/'critic_evidence/rig_v06/Independent-V06-Body-Review.md').read_bytes()).hexdigest(),'v07_release_approved':False}
(HERE/'body-evidence-transfer-verification.json').write_text(json.dumps(result,indent=2)+'\n');print(json.dumps(result,indent=2))
