#!/usr/bin/env python3
"""Fit Little-pad approach while penalizing actual isolated-thumb/palm overlap.

The fit objective uses nearest triangles on the unmoving Hand-dominant palm.
Its centroid shortlist is only an optimization aid, never a collision gate;
the complete hand versus whole mesh is checked after each bounded solution.
"""
import json
import numpy as np
from scipy.optimize import least_squares
from scipy.spatial import cKDTree
from fit_thumb_motion import ROOT,Trial,C,sha
from fit_functional_thumb_opposition_v02 import PatchEndpoint,LOWER2,UPPER2
from test_functional_thumb_paths import NamedHandSkin
from classify_thumb_trial_contacts import Context


def closest_triangles(points,triangles):
    a,b,c=triangles[:,0],triangles[:,1],triangles[:,2]
    ab,ac=b-a,c-a;n=np.cross(ab,ac);n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-15)
    dist=np.sum((points-a)*n,axis=1);projected=points-dist[:,None]*n
    v=projected-a;d00=np.sum(ab*ab,1);d01=np.sum(ab*ac,1);d11=np.sum(ac*ac,1);d20=np.sum(v*ab,1);d21=np.sum(v*ac,1)
    den=d00*d11-d01*d01
    b1=np.divide(d11*d20-d01*d21,den,out=np.zeros(len(v)),where=np.abs(den)>1e-30)
    b2=np.divide(d00*d21-d01*d20,den,out=np.zeros(len(v)),where=np.abs(den)>1e-30)
    valid=(b1>=0)&(b2>=0)&(b1+b2<=1)&(np.abs(den)>1e-30)
    choices=[projected];dd=[np.where(valid,dist*dist,np.inf)]
    for first,last in [(a,b),(b,c),(c,a)]:
        edge=last-first;t=np.clip(np.sum((points-first)*edge,1)/np.maximum(np.sum(edge*edge,1),1e-30),0,1)
        p=first+t[:,None]*edge;choices.append(p);dd.append(np.sum((p-points)**2,1))
    selected=np.argmin(np.stack(dd,1),axis=1);result=np.stack(choices,1)[np.arange(len(points)),selected]
    return result,n


class ClearanceEndpoint(PatchEndpoint):
    def __init__(self,trial,skin,pads,side,anatomy,patches,map_path):
        super().__init__(trial,pads,side,'little',anatomy,patches);self.skin=skin;m=trial.model
        with np.load(map_path)as z:owner=z['distal_owner'][z['original_to_unique']]
        self.thumb_core=np.flatnonzero(owner==(4 if side=='L' else 9))
        hand=skin.ids['Hand.'+side];mass=np.where(skin.ji==hand,skin.ww,0).sum(1)
        sign=1 if side=='L'else-1;u=m.pos[:,0]*sign
        mask=((mass>.99)&(u>.63)&(u<.758))[m.faces].all(1)
        self.palm_faces=np.flatnonzero(mask);assert len(self.palm_faces)>100
        _,world=trial.mixer.matrices(*trial.mixer.sample_local('HandRanges',0.))
        p,_=skin.evaluate(world);self.palm=p[m.faces[self.palm_faces]]
        self.tree=cKDTree(self.palm.mean(1));self.query_k=min(16,len(self.palm))
        self.all_rows=np.unique(np.r_[self.thumb_core,*[r.ravel()for r in self.patch_rows]])
        self.lookup=np.full(len(m.pos),-1,int);self.lookup[self.all_rows]=np.arange(len(self.all_rows))

    def partial(self,x):
        *_,world=self.matrices(x);m=self.trial.model;mats=self.skin.matrices(world);r=self.all_rows
        blend=np.einsum('vk,vkij->vij',self.skin.ww[r],mats[self.skin.ji[r]])
        p=np.einsum('vij,vj->vi',blend[:,:3,:3],m.pos[r])+blend[:,:3,3]
        return p

    def measure(self,x):
        pp=self.partial(x);points=[];normals=[]
        for rows in self.patch_rows:
            p=pp[self.lookup[rows]];n=np.cross(p[:,1]-p[:,0],p[:,2]-p[:,0]);n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-15)
            points.append(p.mean(1));normals.append(n)
        a,b=points;an,bn=normals
        delta=(a[:,None]-b[None]-.001*bn[None])*1000;nr=(an[:,None]+bn[None])*10
        score=np.sum(delta*delta,2)+np.sum(nr*nr,2);i,j=np.unravel_index(int(np.argmin(score)),score.shape)
        core=pp[self.lookup[self.thumb_core]];_,ids=self.tree.query(core,k=self.query_k)
        target=self.palm[ids.ravel()];source=np.repeat(core,self.query_k,axis=0)
        nearest,nn=closest_triangles(source,target);dsq=np.sum((source-nearest)**2,1).reshape(len(core),-1)
        best=dsq.argmin(1);ix=np.arange(len(core))*self.query_k+best
        signed=np.sum((source[ix]-nearest[ix])*nn[ix],1)
        return np.array([a[i],b[j]]),np.array([an[i],bn[j]]),[int(self.patch_faces[0][i]),int(self.patch_faces[1][j])],signed

    def residual(self,x,seed):
        p,n,_,clearance=self.measure(x);coherent=x[5:8]-np.array([.45,.48,.30])*x[9]
        return np.r_[(p[0]-p[1]-.001*n[1])*1000,(n[0]+n[1])*10,
            np.maximum(.00025-clearance,0)*2000,.02*(x-seed)/(UPPER2-LOWER2),x[8]*2,coherent*np.array([.5,.25,.15])]


def main():
    base=ROOT/'evidence/rig_v05/functional_thumb_opposition';out=base/'little_clearance_endpoint';out.mkdir(exist_ok=True)
    if(out/'report.json').exists():raise FileExistsError(out/'report.json')
    candidate=ROOT/'local_rig/character1-slender-rig-v05.glb';branch=ROOT/'evidence/rig_v05/thumb_branch_field_fit/branch_partition_weights.npz'
    semantics=ROOT/'local_rig/repaired_rig_v03_correctives/semantics.json';map_path=ROOT/'evidence/hand_weights/thumb_branch_v02d/ownership.npz'
    folder=base/'integration_hand_base_v02';weights=folder/'hand_weights_overlay.npz';contract=folder/'helper_contract.json'
    pad_path=ROOT/'evidence/rig_v05/thumb_cmc_spherical_diagnosis/path_classification/report.json';anatomy_path=ROOT/'evidence/rig_v05/thumb_anatomy_diagnosis/thumb-branch-analysis.json';patch_path=base/'endpoints_v02/source_pad_patches.json'
    files=[candidate,branch,semantics,map_path,weights,contract,pad_path,anatomy_path,patch_path];hashes={str(p.relative_to(ROOT)):sha(p)for p in files}
    trial=Trial(candidate,branch,semantics);skin=NamedHandSkin(trial,weights,contract);context=Context(trial);context.joint_names=skin.names
    trial.model.joints,trial.model.weights=skin.ji,skin.ww
    pads=json.loads(pad_path.read_text())['sourcePadWitnesses'];anatomy=json.loads(anatomy_path.read_text());patches=json.loads(patch_path.read_text())
    report={'status':'LITTLE_REACH_WITH_ACTUAL_PALM_CLEARANCE_TRIAL_NOT_APPROVED','inputSha256':hashes,'codeSha256':sha(__file__),
        'scope':'Same fitting bounds, actual distal pad surface goal and coherent neighbor curls. Additional signed nearest-triangle objective protects actual isolated-thumb core from static Hand-dominant palm. The full-surface scan is the evidence gate; optimization proxy is explicitly approximate.',
        'sides':[]}
    thumb_mask=np.array([n.startswith('Thumb')for n in skin.names]);thumb_major=(np.where(thumb_mask[skin.ji],skin.ww,0).sum(1)[trial.model.faces].max(1)>.1)
    for side in ['L','R']:
        ep=ClearanceEndpoint(trial,skin,pads,side,anatomy,patches,map_path)
        seeds=[np.array([1.4,.65,.8,.2,.1,1.0,1.1,.3,-.25,1.65]),np.array([.9,.55,1.,.3,.15,1.15,.8,.5,-.2,1.6])];solves=[]
        for seed in seeds:
            fit=least_squares(ep.residual,seed,args=(seed,),bounds=(LOWER2,UPPER2),max_nfev=250,ftol=1e-9,xtol=1e-9,gtol=1e-9,x_scale='jac')
            p,n,faces,signed=ep.measure(fit.x);solves.append({'parameters':fit.x.tolist(),'degreesFirstNine':np.degrees(fit.x[:9]).tolist(),'commonCurl':float(fit.x[9]),'cost':float(fit.cost),'nfev':fit.nfev,
                'padFaces':faces,'padGapM':float(np.linalg.norm(p[0]-p[1])),'targetOffsetErrorM':float(np.linalg.norm(p[0]-p[1]-.001*n[1])),
                'outwardNormalDot':float(n[0]@n[1]),'minimumApproximatePalmSignedDistanceM':float(signed.min()),'negativePalmSamples':int((signed<0).sum())})
        best=min(solves,key=lambda x:x['cost']);tr,q,sc,local,world=ep.matrices(np.array(best['parameters']));p,n=skin.evaluate(world)
        es,stats=C.scan(p,trial.model.faces,trial.affected);events=list(es.values());te=[e for e in events if thumb_major[[e['face_a'],e['face_b']]].any()]
        archive=out/f'{side}_virtual_endpoint.npz';np.savez_compressed(archive,positions=p,normals=n,translation=tr,rotation=q,scale=sc,local=local,global_matrices=world)
        row={'side':side,'solves':solves,'selected':best,'eventCount':len(events),'thumbMajorEventCount':len(te),'events':events,'thumbPhysicalContext':[context.event(e,p)for e in te],
            'statistics':stats,'handEdgeStrain':trial.strain(p),'archiveSha256':sha(archive)}
        (out/f'{side}_report.json').write_text(json.dumps(row,indent=2)+'\n');report['sides'].append({k:v for k,v in row.items()if k not in ['events','thumbPhysicalContext']})
        (out/'report.partial.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps({'side':side,'gapM':best['padGapM'],'errorM':best['targetOffsetErrorM'],'thumbMajorEvents':len(te),'events':len(events),'degrees':best['degreesFirstNine'],'palmMin':best['minimumApproximatePalmSignedDistanceM']}),flush=True)
    report['inputHashesUnchanged']=hashes=={str(p.relative_to(ROOT)):sha(p)for p in files};assert report['inputHashesUnchanged'];(out/'report.json').write_text(json.dumps(report,indent=2)+'\n')


if __name__=='__main__':main()
