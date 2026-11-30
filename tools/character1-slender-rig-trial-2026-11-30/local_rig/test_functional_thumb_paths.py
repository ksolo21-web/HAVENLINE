#!/usr/bin/env python3
"""Screen declared thumb-first functional contact paths on exact virtual skin.

The fitted thumb reaches its final clearance pose while the fingers are open;
the unchanged target finger posture then closes toward it. Return traverses the
same path backward. This is a bounded path screen, not arbitrary hand motion.
"""
import argparse
import json
import time
import numpy as np
from scipy.spatial.transform import Rotation,Slerp
from fit_thumb_motion import ROOT,Trial,C,sha,smooth
from classify_thumb_trial_contacts import Context


class NamedHandSkin:
    def __init__(self,trial,weights_path,contract_path):
        self.trial=trial;model=trial.model
        with np.load(weights_path)as z:self.ji=z['joints'].astype(np.int64);self.ww=z['weights'].copy();self.names=z['joint_names'].tolist()
        self.ids={n:i for i,n in enumerate(self.names)}
        self.original_names=[model.j['nodes'][n]['name']for n in model.skin['joints']]
        self.original_ids={n:i for i,n in enumerate(self.original_names)}
        self.contract=json.loads(contract_path.read_text());self.transforms=self.contract['transforms']
        assert self.names[:len(self.original_names)]==self.original_names

    def matrices(self,world):
        model=self.trial.model;mats=list(world[model.skin['joints']]@model.ibm)
        mats.extend([None]*(len(self.names)-len(mats)))
        for h in self.transforms:
            a,b=[self.trial.names[h[k]]for k in ['first','last']]
            ra,rb=Rotation.from_matrix(world[a,:3,:3]),Rotation.from_matrix(world[b,:3,:3])
            hm=np.eye(4);hm[:3,:3]=(ra*Rotation.from_rotvec((ra.inv()*rb).as_rotvec()*h['fraction'])).as_matrix()
            anchor=self.trial.names[h.get('anchor',h['last'])];hm[:3,3]=world[anchor,:3,3]
            mats[self.ids[h['target']]]=hm@model.ibm[self.original_ids[h.get('anchor',h['last'])]]
        return np.asarray(mats)

    def evaluate(self,world):
        model=self.trial.model;mats=self.matrices(world)
        blend=np.einsum('vk,vkij->vij',self.ww,mats[self.ji])
        p=np.einsum('vij,vj->vi',blend[:,:3,:3],model.pos)+blend[:,:3,3]
        n=np.einsum('vij,vj->vi',blend[:,:3,:3],model.norm);n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-15)
        return p,n


def mix_quat(a,b,f):
    dot=np.sum(a*b,axis=1);b=np.where(dot[:,None]<0,-b,b);dot=np.abs(dot)
    angle=np.arccos(np.clip(dot,-1,1));sine=np.sin(angle)
    lo=np.divide(np.sin((1-f)*angle),sine,out=np.full(len(a),1-f),where=sine>1e-7)
    hi=np.divide(np.sin(f*angle),sine,out=np.full(len(a),f),where=sine>1e-7)
    q=lo[:,None]*a+hi[:,None]*b;q/=np.linalg.norm(q,axis=1,keepdims=True);return q


def endpoint(trial,case):
    base=ROOT/'evidence/rig_v05/functional_thumb_opposition'
    if case=='little':
        path=base/'little_side_opposition_v02/both_hands_virtual_endpoint.npz'
        with np.load(path)as z:result=[z[k].copy()for k in ['translation','rotation','scale']]
        return result,[path]
    if case=='grip':
        path=base/'relaxed_fist_exposed_surface/both_hands_virtual_endpoint.npz'
        with np.load(path)as z:result=[z[k].copy()for k in ['translation','rotation','scale']]
        return result,[path]
    paths=[base/f'endpoints_v02/{side}_index/virtual_endpoint.npz'for side in ['L','R']]
    with np.load(paths[0])as z:result=[z[k].copy()for k in ['translation','rotation','scale']]
    ids=[trial.names[f'{digit}{k}.R']for digit in ['Thumb','Index','Middle','Ring','Little']for k in [1,2,3]]
    with np.load(paths[1])as z:
        for i,k in enumerate(['translation','rotation','scale']):result[i][ids]=z[k][ids]
    return result,paths


def pose(trial,start,goal,u,thumb_fraction=.35):
    thumb=[trial.names[f'Thumb{k}.{s}']for s in ['L','R']for k in [1,2,3]]
    fingers=[trial.names[f'{d}{k}.{s}']for s in ['L','R']for d in ['Index','Middle','Ring','Little']for k in [1,2,3]]
    tr,q,sc=[x.copy()for x in start]
    a=float(smooth(u/thumb_fraction));b=float(smooth((u-thumb_fraction)/(1-thumb_fraction)))
    for rows,f in [(thumb,a),(fingers,b)]:
        q[rows]=mix_quat(start[1][rows],goal[1][rows],f)
        tr[rows]=(1-f)*start[0][rows]+f*goal[0][rows];sc[rows]=(1-f)*start[2][rows]+f*goal[2][rows]
    local,world=trial.mixer.matrices(tr,q,sc)
    return tr,q,sc,local,world,{'thumbProgress':a,'fingerProgress':b}


def main():
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--out',default=ROOT/'evidence/rig_v05/functional_thumb_opposition/staged_paths_v01',type=type(ROOT))
    parser.add_argument('--weights',type=type(ROOT));parser.add_argument('--contract',type=type(ROOT))
    parser.add_argument('--cases',nargs='+',choices=['index','grip','little'],default=['index','grip']);args=parser.parse_args()
    out=args.out.resolve();out.mkdir(parents=True,exist_ok=True)
    if(out/'report.json').exists():raise FileExistsError(out/'report.json')
    candidate=ROOT/'local_rig/character1-slender-rig-v05.glb';branch=ROOT/'evidence/rig_v05/thumb_branch_field_fit/branch_partition_weights.npz'
    semantics=ROOT/'local_rig/repaired_rig_v03_correctives/semantics.json'
    folder=ROOT/'evidence/rig_v05/functional_thumb_opposition/index_dip_sampled_support/samples_3'
    weights=(args.weights or folder/'hand_weights_overlay.npz').resolve();contract=(args.contract or folder/'helper_contract.json').resolve()
    files=[candidate,branch,semantics,weights,contract];hashes={str(p.relative_to(ROOT)):sha(p)for p in files}
    trial=Trial(candidate,branch,semantics);skin=NamedHandSkin(trial,weights,contract);context=Context(trial);context.joint_names=skin.names
    trial.model.joints,trial.model.weights=skin.ji,skin.ww
    thumb_ids=np.array([n.startswith('Thumb')for n in skin.names]);thumb_mass=np.sum(np.where(thumb_ids[skin.ji],skin.ww,0),axis=1)
    # All events are preserved. This tag only locates substantive thumb fields
    # for cause attribution; it never changes the full-surface scan scope.
    thumb_major=thumb_mass[trial.model.faces].max(1)>.1
    times=np.unique(np.r_[np.linspace(0,1,17),.35,.35-1e-5,.35+1e-5])
    report={'status':'FUNCTIONAL_THUMB_FIRST_PATH_SCREEN_PENDING_REVIEW','inputSha256':hashes,'codeSha256':sha(__file__),
        'method':'Thumb local shortest-arc rotations reach the fitted endpoint during0..35percent of approach; actual fitted finger posture closes during35..100percent. Both phases use smoothstep. Reverse return follows the identical geometry backward. No new joint amplitude, skin or source edit.',
        'sampling':'20 exact approach fractions per case, including phase-boundary neighborhoods. This is a targeted path screen; final exported motion still requires dense whole-cycle validation.',
        'cases':[]}
    for case in args.cases:
        goal,paths=endpoint(trial,case);start=trial.mixer.sample_local('HandRanges',0.)
        caseout=out/case;caseout.mkdir(exist_ok=True);rows=[]
        for k,u in enumerate(times):
            tr,q,sc,local,world,progress=pose(trial,start,goal,float(u));p,n=skin.evaluate(world)
            events,stats=C.scan(p,trial.model.faces,trial.affected);es=list(events.values());te=[e for e in es if thumb_major[[e['face_a'],e['face_b']]].any()]
            archive=caseout/f'pose_{k:02d}.npz';np.savez_compressed(archive,positions=p,normals=n,translation=tr,rotation=q,scale=sc,local=local,global_matrices=world)
            row={'approachFraction':float(u),'progress':progress,'eventCount':len(es),'thumbMajorEventCount':len(te),'events':es,
                'thumbPhysicalContext':[context.event(e,p)for e in te],'statistics':stats,'handEdgeStrain':trial.strain(p),
                'poseArchive':str(archive.relative_to(ROOT)),'poseSha256':sha(archive)}
            rows.append(row);print(json.dumps({'case':case,'u':float(u),'events':len(es),'thumbMajor':len(te)}),flush=True)
            (caseout/'report.partial.json').write_text(json.dumps({'poses':rows},indent=2)+'\n')
        result={'case':case,'endpointInputSha256':{str(x.relative_to(ROOT)):sha(x)for x in paths},'poses':rows}
        (caseout/'report.json').write_text(json.dumps(result,indent=2)+'\n')
        report['cases'].append({'case':case,'poseCount':len(rows),'thumbMajorEventCounts':[r['thumbMajorEventCount']for r in rows],
            'fullReportSha256':sha(caseout/'report.json')})
    report['inputHashesUnchanged']=hashes=={str(p.relative_to(ROOT)):sha(p)for p in files};assert report['inputHashesUnchanged']
    (out/'report.json').write_text(json.dumps(report,indent=2)+'\n')


if __name__=='__main__':main()
