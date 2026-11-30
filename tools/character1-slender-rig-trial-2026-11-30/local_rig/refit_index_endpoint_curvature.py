#!/usr/bin/env python3
"""Redistribute a contact endpoint using actual Index surface strain.

No joint range is lowered. The same pad faces, source pivots, CMC skin and
fitting bounds remain. Soft edge-length regularization uses the redundant
MCP/PIP/DIP/thumb degrees of freedom; all crossings are evaluated afterward.
"""
from pathlib import Path
import json
import numpy as np
from scipy.optimize import least_squares
from fit_thumb_motion import ROOT,Trial,C,sha
from fit_functional_thumb_opposition_v02 import PatchEndpoint,LOWER2,UPPER2
from fit_sampled_thumb_cmc import SampledCmc
from screen_index_dip_volume import cmc_matrices
from classify_thumb_trial_contacts import Context


class CurvatureEndpoint(PatchEndpoint):
    def __init__(self,trial,sampled,pads,side,anatomy,patches,map_path,selected_faces):
        super().__init__(trial,pads,side,'index',anatomy,patches);self.sampled=sampled
        self.contact_faces=np.array(selected_faces,int);model=trial.model
        with np.load(map_path)as z:owner=z['distal_owner'][z['original_to_unique']]
        label=0 if side=='L' else 5
        selected=(owner[model.faces]==label).all(1)
        fs=model.faces[selected];edges=np.unique(np.sort(np.concatenate([fs[:,[0,1]],fs[:,[1,2]],fs[:,[2,0]]]),axis=1),axis=0)
        lengths=np.linalg.norm(model.pos[edges[:,1]].astype(float)-model.pos[edges[:,0]],axis=1)
        keep=lengths>1e-4;self.edges,self.rest_lengths=edges[keep],lengths[keep]
        self.rows=np.unique(np.r_[self.edges.ravel(),model.faces[self.contact_faces].ravel()])
        self.lookup=np.full(len(model.pos),-1,int);self.lookup[self.rows]=np.arange(len(self.rows))

    def evaluate_partial(self,x):
        *_,world=self.matrices(x);mats=cmc_matrices(self.sampled,world);model=self.trial.model
        rows=self.rows;blend=np.einsum('vk,vkij->vij',self.sampled.ww[rows],mats[self.sampled.ji[rows]])
        positions=np.einsum('vij,vj->vi',blend[:,:3,:3],model.pos[rows])+blend[:,:3,3]
        p=positions[self.lookup[model.faces[self.contact_faces]]]
        n=np.cross(p[:,1]-p[:,0],p[:,2]-p[:,0]);n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-15)
        e=positions[self.lookup[self.edges]];ratio=np.linalg.norm(e[:,1]-e[:,0],axis=1)/self.rest_lengths
        return p.mean(1),n,ratio

    def residual(self,x,seed):
        p,n,ratio=self.evaluate_partial(x)
        # Surface-quality preference, not a pass gate or a revised angular bound.
        strain=np.r_[np.maximum(.55-ratio,0),np.maximum(ratio-1.6,0)]*.65
        return np.r_[(p[0]-p[1]-.001*n[1])*1000,(n[0]+n[1])*15,
                     .01*(x-seed)/(UPPER2-LOWER2),x[8]*2,strain]


def main():
    out=ROOT/'evidence/rig_v05/functional_thumb_opposition/index_curvature_refit';out.mkdir(parents=True,exist_ok=True)
    if(out/'report.json').exists():raise FileExistsError(out/'report.json')
    candidate=ROOT/'local_rig/character1-slender-rig-v05.glb';weights=ROOT/'evidence/rig_v05/thumb_branch_field_fit/branch_partition_weights.npz'
    semantics=ROOT/'local_rig/repaired_rig_v03_correctives/semantics.json';map_path=ROOT/'evidence/hand_weights/thumb_branch_v02d/ownership.npz'
    anatomy_path=ROOT/'evidence/rig_v05/thumb_anatomy_diagnosis/thumb-branch-analysis.json'
    patch_path=ROOT/'evidence/rig_v05/functional_thumb_opposition/endpoints_v02/source_pad_patches.json'
    pad_path=ROOT/'evidence/rig_v05/thumb_cmc_spherical_diagnosis/path_classification/report.json'
    files=[candidate,weights,semantics,map_path,anatomy_path,patch_path,pad_path];hashes={str(p.relative_to(ROOT)):sha(p)for p in files}
    trial=Trial(candidate,weights,semantics);sampled=SampledCmc(trial,5);context=Context(trial);context.joint_names=sampled.names
    trial.model.joints,trial.model.weights=sampled.ji.astype(np.int64),sampled.ww
    pads=json.loads(pad_path.read_text())['sourcePadWitnesses'];anatomy=json.loads(anatomy_path.read_text());patches=json.loads(patch_path.read_text())
    report={'status':'CONTACT_PRESERVING_CURVATURE_REDISTRIBUTION_NOT_APPROVED','inputSha256':hashes,'codeSha256':sha(__file__),
        'boundsUnchanged':[LOWER2.tolist(),UPPER2.tolist()],
        'objective':'Same actual source pad triangle contact and opposed normal goal; soft penalties for Index core edge ratio below0.55 or above1.6. No new angular limit, no skin edit, no changes to isolated/full-grip diagnostic ranges.', 'sides':[]}
    for side in ['L','R']:
        previous_path=ROOT/f'evidence/rig_v05/functional_thumb_opposition/endpoints_v02/{side}_index/report.json'
        previous=json.loads(previous_path.read_text());old=previous['selected'];seed=np.array(old['parameters'])
        ep=CurvatureEndpoint(trial,sampled,pads,side,anatomy,patches,map_path,old['selectedPatchFaces'])
        fit=least_squares(ep.residual,seed,args=(seed,),bounds=(LOWER2,UPPER2),max_nfev=300,ftol=1e-10,xtol=1e-10,gtol=1e-10,x_scale='jac')
        centers,normals,ratios=ep.evaluate_partial(fit.x);tr,q,scale,local,world=ep.matrices(fit.x);p,n,_=sampled.evaluate(world)
        events,stats=C.scan(p,trial.model.faces,trial.affected);es=list(events.values())
        archive=out/f'{side}_virtual_endpoint.npz';np.savez_compressed(archive,positions=p,normals=n,translation=tr,rotation=q,scale=scale,local=local,global_matrices=world)
        row={'side':side,'previousReportSha256':sha(previous_path),'parameters':fit.x.tolist(),'angleDegreesFirstNine':np.degrees(fit.x[:9]).tolist(),
            'previousParameters':old['parameters'],'cost':float(fit.cost),'nfev':fit.nfev,'solverStatus':int(fit.status),
            'selectedPatchFaces':old['selectedPatchFaces'],'padPositionsM':centers.tolist(),'padNormals':normals.tolist(),
            'padGapM':float(np.linalg.norm(centers[0]-centers[1])),
            'targetOffsetErrorM':float(np.linalg.norm(centers[0]-centers[1]-.001*normals[1])),
            'outwardNormalDot':float(normals[0]@normals[1]),'indexEdgeRatioRange':[float(ratios.min()),float(ratios.max())],
            'eventCount':len(es),'events':es,'statistics':stats,'physicalEventContext':[context.event(e,p)for e in es],
            'handEdgeStrain':trial.strain(p),'archiveSha256':sha(archive)}
        (out/f'{side}_report.json').write_text(json.dumps(row,indent=2)+'\n')
        report['sides'].append({k:v for k,v in row.items()if k not in ['events','physicalEventContext']})
        (out/'report.partial.json').write_text(json.dumps(report,indent=2)+'\n')
        print(json.dumps({k:row[k]for k in ['side','eventCount','padGapM','targetOffsetErrorM','outwardNormalDot','indexEdgeRatioRange','angleDegreesFirstNine']}),flush=True)
    report['inputHashesUnchanged']=hashes=={str(p.relative_to(ROOT)):sha(p)for p in files}
    (out/'report.json').write_text(json.dumps(report,indent=2)+'\n');assert report['inputHashesUnchanged']


if __name__=='__main__':main()
