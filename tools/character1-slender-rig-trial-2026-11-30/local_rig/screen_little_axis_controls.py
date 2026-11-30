#!/usr/bin/env python3
"""Separate CMC interpolation collapse from the fitted source pronation axis."""
import json
import numpy as np
from scipy.spatial.transform import Rotation
from fit_thumb_motion import ROOT,Trial,C,sha
from test_functional_thumb_paths import NamedHandSkin
from classify_thumb_trial_contacts import Context


def spherical_cmc(trial,skin,world,side):
    m=trial.model;mats=skin.matrices(world);blend=np.einsum('vk,vkij->vij',skin.ww,mats[skin.ji])
    p=np.einsum('vij,vj->vi',blend[:,:3,:3],m.pos)+blend[:,:3,3];n=np.einsum('vij,vj->vi',blend[:,:3,:3],m.norm)
    group={skin.ids['Hand.'+side]:0.,skin.ids['ThumbCMC25.'+side]:.25,skin.ids['ThumbSupport.'+side]:.5,skin.ids['ThumbCMC75.'+side]:.75,skin.ids['Thumb1.'+side]:1.}
    mass=np.zeros(len(p));weighted=np.zeros(len(p))
    for j,f in group.items():
        w=np.where(skin.ji==j,skin.ww,0).sum(1).astype(float);mass+=w;weighted+=w*f
    rows=np.flatnonzero(mass>0);f=weighted[rows]/mass[rows]
    h,t=skin.ids['Hand.'+side],skin.ids['Thumb1.'+side]
    center=np.linalg.inv(m.ibm[skin.original_ids['Thumb1.'+side]])[:3,3]
    a=Rotation.from_matrix(mats[h,:3,:3]);b=Rotation.from_matrix(mats[t,:3,:3]);rot=a*Rotation.from_rotvec((a.inv()*b).as_rotvec()*f[:,None])
    ca=mats[h,:3,:3]@center+mats[h,:3,3];cb=mats[t,:3,:3]@center+mats[t,:3,3]
    pp=m.pos[rows].astype(float);nn=m.norm[rows].astype(float)
    p[rows]+=mass[rows,None]*((1-f[:,None])*ca+f[:,None]*cb+rot.apply(pp-center));n[rows]+=mass[rows,None]*rot.apply(nn)
    for j in group:
        w=np.where(skin.ji[rows]==j,skin.ww[rows],0).sum(1)
        p[rows]-=w[:,None]*(pp@mats[j,:3,:3].T+mats[j,:3,3]);n[rows]-=w[:,None]*(nn@mats[j,:3,:3].T)
    n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-15)
    return p,n


def main():
    base=ROOT/'evidence/rig_v05/functional_thumb_opposition';out=base/'little_side_axis_controls';out.mkdir(exist_ok=True)
    if(out/'report.json').exists():raise FileExistsError(out/'report.json')
    candidate=ROOT/'local_rig/character1-slender-rig-v05.glb';branch=ROOT/'evidence/rig_v05/thumb_branch_field_fit/branch_partition_weights.npz';semantics=ROOT/'local_rig/repaired_rig_v03_correctives/semantics.json'
    folder=base/'finger_pip_volume/v02/half_angle';weights=folder/'hand_weights_overlay.npz';contract=folder/'helper_contract.json';pose=base/'little_side_opposition_v01/both_hands_virtual_endpoint.npz'
    anatomy_path=ROOT/'evidence/rig_v05/thumb_anatomy_diagnosis/thumb-branch-analysis.json';anatomy=json.loads(anatomy_path.read_text());left=next(x for x in anatomy['sides']if x['side']=='L')
    trial=Trial(candidate,branch,semantics);skin=NamedHandSkin(trial,weights,contract);context=Context(trial);context.joint_names=skin.names;trial.model.joints,trial.model.weights=skin.ji,skin.ww
    with np.load(pose)as z:tr,q,scale,world=[z[k].copy()for k in ['translation','rotation','scale','global_matrices']]
    qp=q.copy();axis=np.array(trial.frames['Thumb1.L']['positive_flexion_axis_world']);prono=np.array(left['measuredMetacarpalAxisCmcToMcp'])*left['sourceJustifiedPronation']['sign']
    qp[trial.names['Thumb1.L']]=(Rotation.from_rotvec([0,1.1,0])*Rotation.from_rotvec(axis*.65)*Rotation.from_rotvec(prono*1.5)).as_quat()
    localp,worldp=trial.mixer.matrices(tr,qp,scale)
    modes=[('pure_spherical_same_left_cmc',*spherical_cmc(trial,skin,world,'L'),world,q),('left_source_axis_pronation_1p5',*skin.evaluate(worldp),worldp,qp)]
    thumb=np.array([name.startswith('Thumb')for name in skin.names]);mass=np.where(thumb[skin.ji],skin.ww,0).sum(1);major=mass[trial.model.faces].max(1)>.1
    inputs=[candidate,branch,semantics,weights,contract,pose,anatomy_path];report={'status':'LITTLE_SIDE_AXIS_CAUSAL_TRIALS_NOT_APPROVED','inputSha256':{str(p.relative_to(ROOT)):sha(p)for p in inputs},'codeSha256':sha(__file__),'controls':[]}
    for name,p,n,w,qq in modes:
        es,stats=C.scan(p,trial.model.faces,trial.affected);events=list(es.values());te=[e for e in events if major[[e['face_a'],e['face_b']]].any()]
        archive=out/(name+'.npz');np.savez_compressed(archive,positions=p,normals=n,translation=tr,rotation=qq,scale=scale,global_matrices=w)
        row={'mode':name,'eventCount':len(events),'thumbMajorEventCount':len(te),'events':events,'thumbPhysicalContext':[context.event(e,p)for e in te],'statistics':stats,'handEdgeStrain':trial.strain(p),'archiveSha256':sha(archive)}
        report['controls'].append(row);print(json.dumps({'mode':name,'events':len(events),'thumbMajor':len(te)}),flush=True)
    (out/'report.json').write_text(json.dumps(report,indent=2)+'\n')


if __name__=='__main__':main()
