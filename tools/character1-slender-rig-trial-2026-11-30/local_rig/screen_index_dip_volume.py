#!/usr/bin/env python3
"""Left Index DIP spherical-vs-LBS causal screen at the fitted pinch endpoint."""
from pathlib import Path
import json
import numpy as np
from scipy.spatial.transform import Rotation
from fit_thumb_motion import ROOT,Trial,C,sha
from fit_sampled_thumb_cmc import SampledCmc
from classify_thumb_trial_contacts import Context


def cmc_matrices(sampled,world):
    model=sampled.trial.model
    mats=list(world[model.skin['joints']]@model.ibm)
    mats.extend([None]*(len(sampled.names)-len(mats)))
    for item in sampled.transforms:
        first,last=[sampled.trial.names[item[k]]for k in ['first','last']]
        a=Rotation.from_matrix(world[first,:3,:3]);b=Rotation.from_matrix(world[last,:3,:3])
        r=a*Rotation.from_rotvec((a.inv()*b).as_rotvec()*item['fraction'])
        helper=np.eye(4);helper[:3,:3]=r.as_matrix();helper[:3,3]=world[last,:3,3]
        mats[sampled.ids[item['target']]]=helper@model.ibm[sampled.ids[item['last']]]
    return np.asarray(mats)


def skin(model,ji,ww,mats):
    blend=np.einsum('vk,vkij->vij',ww,mats[ji])
    p=np.einsum('vij,vj->vi',blend[:,:3,:3],model.pos)+blend[:,:3,3]
    n=np.einsum('vij,vj->vi',blend[:,:3,:3],model.norm)
    return p,n


def pure_pair(model,ji,ww,mats,first,last):
    p,n=skin(model,ji,ww,mats);before=p.copy()
    h=np.sum(np.where(ji==first,ww,0),axis=1).astype(float)
    t=np.sum(np.where(ji==last,ww,0),axis=1).astype(float)
    mass=h+t;rows=np.flatnonzero(mass>0);f=t[rows]/mass[rows]
    a=Rotation.from_matrix(mats[first,:3,:3]);b=Rotation.from_matrix(mats[last,:3,:3])
    rotation=a*Rotation.from_rotvec((a.inv()*b).as_rotvec()*f[:,None])
    center=np.linalg.inv(model.ibm[last])[:3,3]
    ca=mats[first,:3,:3]@center+mats[first,:3,3]
    cb=mats[last,:3,:3]@center+mats[last,:3,3]
    pp=model.pos[rows].astype(float);nn=model.norm[rows].astype(float)
    p[rows]+=mass[rows,None]*((1-f[:,None])*ca+f[:,None]*cb+rotation.apply(pp-center))
    n[rows]+=mass[rows,None]*rotation.apply(nn)
    for i,weight in [(first,h),(last,t)]:
        p[rows]-=weight[rows,None]*(pp@mats[i,:3,:3].T+mats[i,:3,3])
        n[rows]-=weight[rows,None]*(nn@mats[i,:3,:3].T)
    n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-15)
    return p,n,{'pairAngleRadians':float((a.inv()*b).magnitude()),'pivotEndpointResidualM':float(np.linalg.norm(ca-cb)),
        'changedRows':int((np.linalg.norm(p-before,axis=1)>1e-12).sum())},(h>0)&(t>0)


def main():
    out=ROOT/'evidence/rig_v05/functional_thumb_opposition/left_index_dip_volume'
    out.mkdir(parents=True,exist_ok=True)
    if(out/'report.json').exists():raise FileExistsError(out/'report.json')
    candidate=ROOT/'local_rig/character1-slender-rig-v05.glb';weights=ROOT/'evidence/rig_v05/thumb_branch_field_fit/branch_partition_weights.npz'
    semantics=ROOT/'local_rig/repaired_rig_v03_correctives/semantics.json'
    pose_path=ROOT/'evidence/rig_v05/functional_thumb_opposition/endpoints_v02/L_index/virtual_endpoint.npz'
    endpoint_report=pose_path.parent/'report.json'
    inputs={str(p.relative_to(ROOT)):sha(p)for p in [candidate,weights,semantics,pose_path,endpoint_report]}
    trial=Trial(candidate,weights,semantics);model=trial.model;sampled=SampledCmc(trial,5)
    with np.load(pose_path)as z:world=z['global_matrices']
    ji,ww=sampled.ji.astype(np.int64),sampled.ww.copy();mats=cmc_matrices(sampled,world)
    first,last=[sampled.ids[n]for n in ['Index2.L','Index3.L']]
    base,base_n=skin(model,ji,ww,mats)
    pure,pure_n,mechanics,mixed=pure_pair(model,ji,ww,mats,first,last)
    with np.load(ROOT/'evidence/hand_weights/thumb_branch_v02d/ownership.npz')as z:
        inv=z['original_to_unique'];owner=z['distal_owner']
    index_faces=(owner[inv[model.faces]]==0).all(1)
    prior=json.loads(endpoint_report.read_text());pad_faces=np.asarray(prior['selected']['selectedPatchFaces'])
    context=Context(trial);context.joint_names=sampled.names
    result=[]
    for mode,p,n in [('cmc5_baseline',base,base_n),('pure_spherical_dip',pure,pure_n)]:
        model.joints,model.weights=ji,ww
        events,stats=C.scan(p,model.faces,trial.affected);es=list(events.values())
        dip_self=[e for e in es if index_faces[e['face_a']]and index_faces[e['face_b']]and mixed[model.faces[[e['face_a'],e['face_b']]]].any()]
        pts=p[model.faces[pad_faces]];centers=pts.mean(1);nn=np.cross(pts[:,1]-pts[:,0],pts[:,2]-pts[:,0]);nn/=np.linalg.norm(nn,axis=1,keepdims=True)
        row={'mode':mode,'eventCount':len(es),'indexDipSelfCrossingCount':len(dip_self),'events':es,
             'dipPhysicalContext':[context.event(e,p)for e in dip_self],'statistics':stats,'handEdgeStrain':trial.strain(p),
             'padGapM':float(np.linalg.norm(centers[0]-centers[1])),
             'targetOffsetErrorM':float(np.linalg.norm(centers[0]-centers[1]-.001*nn[1])),
             'outwardNormalDot':float(nn[0]@nn[1])}
        np.savez_compressed(out/(mode+'.npz'),positions=p,normals=n/np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-15))
        result.append(row);print(json.dumps({k:row[k]for k in ['mode','eventCount','indexDipSelfCrossingCount','padGapM','targetOffsetErrorM']}),flush=True)
    if result[-1]['indexDipSelfCrossingCount']==0:
        dense=np.zeros((len(model.pos),len(sampled.names)+1));np.add.at(dense,(np.arange(len(dense))[:,None],ji),ww)
        h,t=dense[:,first].copy(),dense[:,last].copy();helper=len(sampled.names)
        dense[:,first]=np.maximum(h-t,0);dense[:,last]=np.maximum(t-h,0);dense[:,helper]=2*np.minimum(h,t)
        assert (dense>0).sum(1).max()<=4
        jnew=np.argsort(dense,axis=1)[:,-4:][:,::-1].astype(np.uint16);wnew=np.take_along_axis(dense,jnew,axis=1).astype(np.float32)
        changed=(h>0)&(t>0);jnew[~changed]=ji[~changed];wnew[~changed]=ww[~changed]
        a=Rotation.from_matrix(world[trial.names['Index2.L'],:3,:3]);b=Rotation.from_matrix(world[trial.names['Index3.L'],:3,:3])
        helper_world=np.eye(4);helper_world[:3,:3]=(a*Rotation.from_rotvec((a.inv()*b).as_rotvec()*.5)).as_matrix()
        helper_world[:3,3]=world[trial.names['Index3.L'],:3,3]
        hm=helper_world@model.ibm[last]
        p,n=skin(model,jnew,wnew,np.concatenate([mats,hm[None]],axis=0))
        model.joints,model.weights=jnew.astype(np.int64),wnew;context.joint_names=sampled.names+['IndexDIPMid.L']
        events,stats=C.scan(p,model.faces,trial.affected);es=list(events.values())
        dip_self=[e for e in es if index_faces[e['face_a']]and index_faces[e['face_b']]and mixed[model.faces[[e['face_a'],e['face_b']]]].any()]
        np.savez_compressed(out/'half_angle_weights.npz',joints=jnew,weights=wnew,joint_names=np.array(context.joint_names),accessor_row_mask=sampled.mask)
        result.append({'mode':'half_angle_dip','eventCount':len(es),'indexDipSelfCrossingCount':len(dip_self),
            'events':es,'dipPhysicalContext':[context.event(e,p)for e in dip_self],'statistics':stats,
            'weightsSha256':sha(out/'half_angle_weights.npz')})
        np.savez_compressed(out/'half_angle_dip.npz',positions=p,normals=n/np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-15))
        print(json.dumps({'mode':'half_angle_dip','events':len(es),'dipSelfEvents':len(dip_self)}),flush=True)
    report={'status':'LEFT_INDEX_DIP_CAUSAL_SCREEN_NOT_APPROVED','inputSha256':inputs,'codeSha256':sha(__file__),
        'mechanics':mechanics,'controls':result,
        'scope':'Same fitted Left Index endpoint and existing five-sample CMC field. Replace only Index2/Index3 LBS pair with spherical interpolation around the fixed source DIP. Actual contact shift is measured, not assumed preserved.',
        'inputHashesUnchanged':inputs=={str(p.relative_to(ROOT)):sha(p)for p in [candidate,weights,semantics,pose_path,endpoint_report]}}
    (out/'report.json').write_text(json.dumps(report,indent=2)+'\n')
    assert report['inputHashesUnchanged']


if __name__=='__main__':main()
