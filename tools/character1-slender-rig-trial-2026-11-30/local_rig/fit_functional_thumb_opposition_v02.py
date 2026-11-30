#!/usr/bin/env python3
"""Coherent whole-hand opposition fit to actual distal palmar surface patches.

The other three fingers use the existing partial/full grip angular envelope.
Topology-owned retained source faces define each real pad patch. Contact may
use their exact triangle centroids rather than forcing one arbitrary source
ray point or facet normal. Full surface collisions remain a blocking result.
"""
from pathlib import Path
import json
import time
import numpy as np
from scipy.optimize import least_squares
from scipy.spatial.transform import Rotation
from fit_thumb_motion import ROOT, Trial, C, sha
from fit_functional_thumb_opposition import Endpoint, NAMES, LOWER, UPPER
from classify_thumb_trial_contacts import Context

LOWER2=np.r_[LOWER,.35]
UPPER2=np.r_[UPPER,2.15]


class PatchEndpoint(Endpoint):
    def __init__(self,trial,pads,side,target,anatomy,patches):
        super().__init__(trial,pads,side,target,anatomy)
        self.patch_faces=[np.asarray(patches[side][d]['finalFaceIds'],int)for d in ['thumb',target]]
        self.patch_rows=[trial.model.faces[f]for f in self.patch_faces]

    def matrices(self,parameters):
        tr,q,scale,local,world=super().matrices(parameters[:9])
        for digit in ['Index','Middle','Ring','Little']:
            if digit.lower()==self.target:continue
            for k,angle in enumerate([.45,.48,.30],1):
                name=f'{digit}{k}.{self.side}'
                axis=np.asarray(self.trial.frames[name]['positive_flexion_axis_world'])
                q[self.trial.names[name]]=Rotation.from_rotvec(axis*angle*parameters[9]).as_quat()
        local,world=self.trial.mixer.matrices(tr,q,scale)
        return tr,q,scale,local,world

    def patch_at(self,parameters):
        *_,world=self.matrices(parameters)
        model=self.trial.model;mats=world[model.skin['joints']]@model.ibm
        allpoints=[];allnormals=[]
        for faces in self.patch_rows:
            rows=faces.reshape(-1)
            blended=np.einsum('vk,vkij->vij',model.weights[rows],mats[model.joints[rows]])
            points=(np.einsum('vij,vj->vi',blended[:,:3,:3],model.pos[rows])+blended[:,:3,3]).reshape(-1,3,3)
            normals=np.cross(points[:,1]-points[:,0],points[:,2]-points[:,0])
            normals/=np.maximum(np.linalg.norm(normals,axis=1,keepdims=True),1e-15)
            allpoints.append(points.mean(1));allnormals.append(normals)
        a,b=allpoints;an,bn=allnormals
        delta=(a[:,None,:]-b[None,:,:]-.001*bn[None,:,:])*1000
        normal=(an[:,None,:]+bn[None,:,:])*15
        score=np.sum(delta*delta,axis=2)+np.sum(normal*normal,axis=2)
        i,j=np.unravel_index(int(np.argmin(score)),score.shape)
        return np.array([a[i],b[j]]),np.array([an[i],bn[j]]),[int(self.patch_faces[0][i]),int(self.patch_faces[1][j])]

    def residual(self,parameters,seed):
        centers,normals,faces=self.patch_at(parameters)
        offset=centers[0]-centers[1]-.001*normals[1]
        # These preferences can guide the solution but cannot turn a failed
        # contact or crossing into a pass. Adduction is explicitly disfavored.
        common=parameters[9]
        coherent=np.array([parameters[5]-.45*common,parameters[6]-.48*common,parameters[7]-.30*common])
        return np.r_[offset*1000.,(normals[0]+normals[1])*15.,
                     .02*(parameters-seed)/(UPPER2-LOWER2),parameters[8]*2.,coherent*np.array([1.,.5,.25])]


def make_patches(model,map_path,landmarks,anatomy,context):
    with np.load(map_path)as z:inverse=z['original_to_unique'];owner=z['distal_owner']
    pp=model.pos.astype(float);tri=pp[model.faces]
    normals=np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0]);normals/=np.maximum(np.linalg.norm(normals,axis=1,keepdims=True),1e-15)
    face_owner=owner[inverse[model.faces]]
    original=np.arange(len(model.faces))<len(context.original_faces)
    patches={}
    for side,sign,offset in [('L',1,0),('R',-1,5)]:
        patches[side]={}
        for digit,label in [('index',0),('little',3),('thumb',4)]:
            joints=landmarks[side]['digits'][digit]['joints']
            if digit=='thumb':
                entry=next(r for r in anatomy['sides']if r['side']==side)
                axis=np.array(entry['projectionAxisCmcToTip']);origin=np.array(joints['CMC']['position'])
                u=(pp-origin)@axis;start=entry['ipProjectionStationM']
            else:u=pp[:,0]*sign;start=abs(joints['DIP']['position'][0])
            chosen=original&(face_owner==offset+label).all(1)&(u[model.faces].min(1)>=start)&(normals[:,1]<-.35)
            ids=np.flatnonzero(chosen)
            assert len(ids)>2,(side,digit,'missing actual palmar pad patch')
            patches[side][digit]={'finalFaceIds':ids.tolist(),'sourceFaceIds':context.original_faces[ids].tolist(),
                'barycentric':[1/3,1/3,1/3],'restCentroidsM':tri[ids].mean(1).tolist(),
                'restGeometricNormals':normals[ids].tolist(),'startStationM':float(start),
                'selection':'Retained original faces whose three vertices are inside the measured distal digit core and beyond its fitted distal-joint station, with source geometric normal on the palmar hemisphere (normal Y < -0.35). No authored walls or fixed-Z digit classifier.'}
    return patches


def main():
    out=ROOT/'evidence/rig_v05/functional_thumb_opposition/endpoints_v02'
    out.mkdir(parents=True,exist_ok=True)
    if(out/'report.json').exists():raise FileExistsError(out/'report.json')
    candidate=ROOT/'local_rig/character1-slender-rig-v05.glb'
    weights=ROOT/'evidence/rig_v05/thumb_branch_field_fit/branch_partition_weights.npz'
    semantics=ROOT/'local_rig/repaired_rig_v03_correctives/semantics.json'
    map_path=ROOT/'evidence/hand_weights/thumb_branch_v02d/ownership.npz'
    pad_path=ROOT/'evidence/rig_v05/thumb_cmc_spherical_diagnosis/path_classification/report.json'
    anatomy_path=ROOT/'evidence/rig_v05/thumb_anatomy_diagnosis/thumb-branch-analysis.json'
    landmark_path=ROOT/'evidence/anatomy_fit/hand-landmarks-and-webs.json'
    previous=ROOT/'evidence/rig_v05/functional_thumb_opposition/endpoints_v01/report.json'
    files=[candidate,weights,semantics,map_path,pad_path,anatomy_path,landmark_path,previous]
    hashes={str(p.relative_to(ROOT)):sha(p)for p in files}
    trial=Trial(candidate,weights,semantics);context=Context(trial)
    pads=json.loads(pad_path.read_text())['sourcePadWitnesses'];anatomy=json.loads(anatomy_path.read_text())
    landmarks=json.loads(landmark_path.read_text())['hands'];old=json.loads(previous.read_text())['endpoints']
    patches=make_patches(trial.model,map_path,landmarks,anatomy,context)
    (out/'source_pad_patches.json').write_text(json.dumps(patches,indent=2)+'\n')
    report={'status':'COHERENT_HAND_FUNCTIONAL_PAD_PATCH_TRIALS_NOT_APPROVED','inputSha256':hashes,'codeSha256':sha(__file__),
        'sourcePadPatchesSha256':sha(out/'source_pad_patches.json'),'parameterNames':NAMES+['other_fingers_common_curl'],
        'authoredFittingBoundsRadiansExceptCurlScale':[LOWER2.tolist(),UPPER2.tolist()],
        'preserved':'Fixed geometry, pivot positions, original files and all non-opposition diagnostic motions; other fingers in this virtual endpoint only use the existing0.35..2.15 grip envelope.',
        'desiredGapM':.001,'endpoints':[]}
    for side in ['L','R']:
        for target in ['index','little']:
            start=time.monotonic();endpoint=PatchEndpoint(trial,pads,side,target,anatomy,patches)
            old_row=next(r for r in old if r['side']==side and r['target']==target)
            seed1=np.r_[old_row['selected']['parametersRadians'],1. if target=='index' else 1.5]
            seed1[8]=0
            seed2=np.array([.65 if target=='index' else 1.65,.85,.85,.25,.15,1.05,1.15,.70,0.,1.25 if target=='index' else 1.8])
            solves=[]
            for seed in [seed1,seed2]:
                fit=least_squares(endpoint.residual,seed,args=(seed,),bounds=(LOWER2,UPPER2),max_nfev=220,
                    ftol=1e-10,xtol=1e-10,gtol=1e-10,x_scale='jac')
                centers,normals,faces=endpoint.patch_at(fit.x)
                solves.append({'parameters':fit.x.tolist(),'angleDegreesFirstNine':np.degrees(fit.x[:9]).tolist(),
                    'otherFingersCommonCurlScale':float(fit.x[9]),'cost':float(fit.cost),'nfev':fit.nfev,
                    'solverStatus':int(fit.status),'solverMessage':fit.message,'selectedPatchFaces':faces,
                    'padPositionsM':centers.tolist(),'padNormals':normals.tolist(),
                    'padGapM':float(np.linalg.norm(centers[0]-centers[1])),
                    'targetOffsetErrorM':float(np.linalg.norm(centers[0]-centers[1]-.001*normals[1])),
                    'outwardNormalDot':float(normals[0]@normals[1])})
            selected=min(solves,key=lambda r:r['cost']);parameters=np.array(selected['parameters'])
            tr,q,scale,local,world=endpoint.matrices(parameters);positions,normals=trial.mixer.skin(world)
            events,stats=C.scan(positions,trial.model.faces,trial.affected)
            folder=out/f'{side}_{target}';folder.mkdir(exist_ok=True)
            archive=folder/'virtual_endpoint.npz'
            np.savez_compressed(archive,positions=positions,normals=normals,translation=tr,rotation=q,scale=scale,local=local,global_matrices=world)
            row={'side':side,'target':target,'solves':solves,'selected':selected,
                 'padKinematicGoalPassed':selected['targetOffsetErrorM']<.0001 and selected['outwardNormalDot']<-.99,
                 'events':list(events.values()),'statistics':stats,'physicalEventContext':[context.event(e,positions)for e in events.values()],
                 'handEdgeStrain':trial.strain(positions),'poseArchive':str(archive.relative_to(ROOT)),
                 'poseSha256':sha(archive),'elapsedSeconds':time.monotonic()-start}
            (folder/'report.json').write_text(json.dumps(row,indent=2)+'\n')
            summary={k:v for k,v in row.items()if k not in ['events','physicalEventContext']};summary['eventCount']=len(events)
            report['endpoints'].append(summary)
            (out/'report.partial.json').write_text(json.dumps(report,indent=2)+'\n')
            print(json.dumps({'side':side,'target':target,'padGoalPassed':row['padKinematicGoalPassed'],'gapM':selected['padGapM'],
                'offsetErrorM':selected['targetOffsetErrorM'],'normalDot':selected['outwardNormalDot'],'events':len(events),
                'angleDegrees':selected['angleDegreesFirstNine'],'otherCurl':selected['otherFingersCommonCurlScale']}),flush=True)
    report['inputHashesUnchanged']=hashes=={str(p.relative_to(ROOT)):sha(p)for p in files}
    (out/'report.json').write_text(json.dumps(report,indent=2)+'\n')
    assert report['inputHashesUnchanged']


if __name__=='__main__':main()
