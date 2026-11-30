#!/usr/bin/env python3
"""Fit a thumb pad to the actual outer phalanges of an unchanged closed fist.

Virtual, frozen-input experiment. The four-finger closure and all non-thumb
local transforms are copied exactly from HandRanges2.7. Only the five thumb
rotation parameters change. Existing sampled CMC skin is used during fitting.
"""
from pathlib import Path
import json
import argparse
import time
import numpy as np
from scipy.optimize import least_squares
from scipy.spatial.transform import Rotation
from fit_thumb_motion import ROOT,Trial,C,sha
from fit_sampled_thumb_cmc import SampledCmc
from screen_index_dip_volume import cmc_matrices
from classify_thumb_trial_contacts import Context

LOWER=np.array([-.25,0.,0.,0.,0.])
UPPER=np.array([2.4,1.6,1.5,.95,.9])


class FistEndpoint:
    def __init__(self,trial,sampled,side,anatomy,patches,template):
        self.trial,self.sampled,self.side=trial,sampled,side
        self.sign=1 if side=='L'else-1
        a=next(r for r in anatomy['sides']if r['side']==side)
        self.axis=np.array(a['measuredMetacarpalAxisCmcToMcp'])
        self.pronation_sign=a['sourceJustifiedPronation']['sign']
        self.template=template
        self.faces=[np.array(patches[side][s]['finalFaceIds'],int)for s in ['thumb','outer_fist']]
        self.rows=[trial.model.faces[f]for f in self.faces]

    def matrices(self,x):
        tr,q,scale=[v.copy()for v in self.template]
        yaw,palmar,pronation,mcp,ip=x;side=self.side
        axis=lambda n:np.array(self.trial.frames[n+'.'+side]['positive_flexion_axis_world'])
        q[self.trial.names['Thumb1.'+side]]=(Rotation.from_rotvec([0,self.sign*yaw,0])*Rotation.from_rotvec(axis('Thumb1')*palmar)*Rotation.from_rotvec(self.axis*self.pronation_sign*pronation)).as_quat()
        q[self.trial.names['Thumb2.'+side]]=Rotation.from_rotvec(axis('Thumb2')*mcp).as_quat()
        q[self.trial.names['Thumb3.'+side]]=Rotation.from_rotvec(axis('Thumb3')*ip).as_quat()
        local,world=self.trial.mixer.matrices(tr,q,scale)
        return tr,q,scale,local,world

    def patch_at(self,x):
        *_,world=self.matrices(x);mats=cmc_matrices(self.sampled,world);m=self.trial.model
        points=[];normals=[]
        for faces in self.rows:
            rows=faces.ravel();blend=np.einsum('vk,vkij->vij',self.sampled.ww[rows],mats[self.sampled.ji[rows]])
            p=(np.einsum('vij,vj->vi',blend[:,:3,:3],m.pos[rows])+blend[:,:3,3]).reshape(-1,3,3)
            n=np.cross(p[:,1]-p[:,0],p[:,2]-p[:,0]);n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-15)
            points.append(p.mean(1));normals.append(n)
        a,b=points;an,bn=normals
        offset=(a[:,None]-b[None]-.001*bn[None])*1000
        nr=(an[:,None]+bn[None])*15
        score=np.sum(offset*offset,axis=2)+np.sum(nr*nr,axis=2)
        i,j=np.unravel_index(int(np.argmin(score)),score.shape)
        return np.array([a[i],b[j]]),np.array([an[i],bn[j]]),[int(self.faces[0][i]),int(self.faces[1][j])]

    def residual(self,x,seed):
        p,n,_=self.patch_at(x)
        return np.r_[(p[0]-p[1]-.001*n[1])*1000,(n[0]+n[1])*15,.02*(x-seed)/(UPPER-LOWER)]


def build_patches(trial,context,map_path,pad_patches,landmarks,exposed=False):
    m=trial.model;p=m.pos.astype(float);tri=p[m.faces]
    n=np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0]);n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-15)
    with np.load(map_path)as z:owner=z['distal_owner'][z['original_to_unique']]
    original=np.arange(len(m.faces))<len(context.original_faces);patches={}
    for side,sign,offset in [('L',1,0),('R',-1,5)]:
        chosen=np.zeros(len(m.faces),bool)
        for digit,label in [('index',0),('middle',1)]:
            joints=landmarks[side]['digits'][digit]['joints'];u=p[:,0]*sign
            lo=abs(joints['MCP']['position'][0]);hi=abs(joints['tip' if exposed else 'DIP']['position'][0])
            source_thumb=np.array(landmarks[side]['digits']['thumb']['joints']['CMC']['position'])
            radial=source_thumb-np.array(joints['MCP']['position']);radial[0]=0;radial/=np.linalg.norm(radial)
            outer=(n[:,1]>.35)|((n@radial)>.35)if exposed else(n[:,1]>.35)
            chosen|=original&(owner[m.faces]==offset+label).all(1)&(u[m.faces].min(1)>=lo)&(u[m.faces].max(1)<=hi)&outer
        ids=np.flatnonzero(chosen);assert len(ids)>10
        patches[side]={'thumb':pad_patches[side]['thumb'],'outer_fist':{'finalFaceIds':ids.tolist(),
            'sourceFaceIds':context.original_faces[ids].tolist(),'selection':('Actual retained original Index/Middle faces, topology-owned, from MCP to tip. Source normal points dorsally or toward the measured thumb CMC in the transverse plane (dot>0.35). No palm or authored wall target; radial side of a closed fist is included.' if exposed else 'Actual retained original dorsal Index/Middle proximal and middle phalanx faces, topology-owned, between measured MCP and DIP stations, source geometric normal Y>0.35.')}}
    return patches


def main():
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--exposed-surface',action='store_true');parser.add_argument('--out',type=Path,default=ROOT/'evidence/rig_v05/functional_thumb_opposition/relaxed_fist_endpoint');args=parser.parse_args()
    out=args.out;out.mkdir(parents=True,exist_ok=True)
    if(out/'report.json').exists():raise FileExistsError(out/'report.json')
    candidate=ROOT/'local_rig/character1-slender-rig-v05.glb';weights=ROOT/'evidence/rig_v05/thumb_branch_field_fit/branch_partition_weights.npz'
    semantics=ROOT/'local_rig/repaired_rig_v03_correctives/semantics.json';map_path=ROOT/'evidence/hand_weights/thumb_branch_v02d/ownership.npz'
    anatomy_path=ROOT/'evidence/rig_v05/thumb_anatomy_diagnosis/thumb-branch-analysis.json'
    landmark_path=ROOT/'evidence/anatomy_fit/hand-landmarks-and-webs.json'
    pad_path=ROOT/'evidence/rig_v05/functional_thumb_opposition/endpoints_v02/source_pad_patches.json'
    files=[candidate,weights,semantics,map_path,anatomy_path,landmark_path,pad_path];hashes={str(p.relative_to(ROOT)):sha(p)for p in files}
    trial=Trial(candidate,weights,semantics);sampled=SampledCmc(trial,5);context=Context(trial);context.joint_names=sampled.names
    trial.model.joints,trial.model.weights=sampled.ji.astype(np.int64),sampled.ww
    anatomy=json.loads(anatomy_path.read_text());landmarks=json.loads(landmark_path.read_text())['hands']
    patches=build_patches(trial,context,map_path,json.loads(pad_path.read_text()),landmarks,args.exposed_surface)
    (out/'source_patches.json').write_text(json.dumps(patches,indent=2)+'\n')
    original=trial.mixer.sample_local('HandRanges',2.7);rest=trial.mixer.sample_local('HandRanges',0.)
    template=[v.copy()for v in original]
    thumb_nodes=[trial.names[f'Thumb{k}.{side}']for side in ['L','R']for k in [1,2,3]]
    support_nodes=[trial.names['ThumbSupport.'+side]for side in ['L','R']]
    template[1][thumb_nodes]=rest[1][thumb_nodes];template[0][support_nodes]=rest[0][support_nodes]
    unchanged=np.ones(len(template[1]),bool);unchanged[thumb_nodes+support_nodes]=False
    assert all(np.array_equal(template[i][unchanged],original[i][unchanged])for i in range(3))
    report={'status':'RELAXED_THUMB_OVER_UNCHANGED_FIST_TRIAL_NOT_APPROVED','inputSha256':hashes,'codeSha256':sha(__file__),
        'parameterNames':['thumb_yaw','thumb_palmar','thumb_source_axis_pronation','thumb_mcp','thumb_ip'],
        'authoredFittingBoundsRadians':[LOWER.tolist(),UPPER.tolist()],
        'preservation':'All four-finger local TRS and other non-thumb nodes exactly equal frozen HandRanges2.7. Only thumb rotations and previously declared sampled CMC helper behavior change. No geometry or original GLB edits.',
        'sides':[]}
    selected=[]
    for side in ['L','R']:
        ep=FistEndpoint(trial,sampled,side,anatomy,patches,template)
        seeds=[np.array([.35,.3,1.1,.2,.1]),np.array([.9,.65,.7,.3,.2])];solves=[]
        for seed in seeds:
            fit=least_squares(ep.residual,seed,args=(seed,),bounds=(LOWER,UPPER),max_nfev=220,ftol=1e-10,xtol=1e-10,gtol=1e-10,x_scale='jac')
            p,n,faces=ep.patch_at(fit.x);solves.append({'parameters':fit.x.tolist(),'degrees':np.degrees(fit.x).tolist(),'cost':float(fit.cost),'nfev':fit.nfev,'status':int(fit.status),
                'padFaces':faces,'padPositionsM':p.tolist(),'padNormals':n.tolist(),'padGapM':float(np.linalg.norm(p[0]-p[1])),
                'targetOffsetErrorM':float(np.linalg.norm(p[0]-p[1]-.001*n[1])),'outwardNormalDot':float(n[0]@n[1])})
        chosen=min(solves,key=lambda x:x['cost']);selected.append(chosen)
        tr,q,sc,local,world=ep.matrices(np.array(chosen['parameters']));p,n,_=sampled.evaluate(world)
        events,stats=C.scan(p,trial.model.faces,trial.affected);es=list(events.values())
        archive=out/f'{side}_virtual_endpoint.npz';np.savez_compressed(archive,positions=p,normals=n,translation=tr,rotation=q,scale=sc,local=local,global_matrices=world)
        row={'side':side,'solves':solves,'selected':chosen,'events':es,'statistics':stats,
            'physicalEventContext':[context.event(e,p)for e in es],'handEdgeStrain':trial.strain(p),'archiveSha256':sha(archive),
            'allNonThumbLocalTransformsExactToFullClosure':all(np.array_equal(v[unchanged],original[i][unchanged])for i,v in enumerate([tr,q,sc]))}
        (out/f'{side}_report.json').write_text(json.dumps(row,indent=2)+'\n')
        report['sides'].append({k:v for k,v in row.items()if k not in ['events','physicalEventContext']});report['sides'][-1]['eventCount']=len(es)
        (out/'report.partial.json').write_text(json.dumps(report,indent=2)+'\n')
        print(json.dumps({'side':side,'gapM':chosen['padGapM'],'errorM':chosen['targetOffsetErrorM'],'normalDot':chosen['outwardNormalDot'],'events':len(es),'degrees':chosen['degrees']}),flush=True)
    tr,q,sc=[v.copy()for v in template]
    for side,choice in zip(['L','R'],selected):
        ep=FistEndpoint(trial,sampled,side,anatomy,patches,template);t2,q2,s2,_,_=ep.matrices(np.array(choice['parameters']))
        ids=[trial.names[f'Thumb{k}.{side}']for k in [1,2,3]];q[ids]=q2[ids]
    local,world=trial.mixer.matrices(tr,q,sc);p,n,_=sampled.evaluate(world)
    events,stats=C.scan(p,trial.model.faces,trial.affected);es=list(events.values())
    archive=out/'both_hands_virtual_endpoint.npz';np.savez_compressed(archive,positions=p,normals=n,translation=tr,rotation=q,scale=sc,local=local,global_matrices=world)
    report['combined']={'eventCount':len(es),'events':es,'statistics':stats,'physicalEventContext':[context.event(e,p)for e in es],
        'handEdgeStrain':trial.strain(p),'archiveSha256':sha(archive),'allNonThumbLocalTransformsExactToFullClosure':all(np.array_equal(v[unchanged],original[i][unchanged])for i,v in enumerate([tr,q,sc]))}
    report['inputHashesUnchanged']=hashes=={str(p.relative_to(ROOT)):sha(p)for p in files}
    (out/'report.json').write_text(json.dumps(report,indent=2)+'\n');assert report['inputHashesUnchanged']
    print(json.dumps({'combinedEvents':len(es),'unchangedNonThumbTrs':report['combined']['allNonThumbLocalTransformsExactToFullClosure']}),flush=True)


if __name__=='__main__':main()
