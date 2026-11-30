#!/usr/bin/env python3
"""Bounded source-pad IK for functional thumb/index and thumb/little contact.

Virtual diagnostics only. Pivots, source geometry and frozen GLB stay intact.
Each side is solved independently using actual source triangle barycentrics.
The authored fitting box is an experiment range, not a biological claim.
Full hand surface crossings remain blocking even when the pad fit converges.
"""
from pathlib import Path
import argparse
import json
import time
import numpy as np
from scipy.optimize import least_squares
from scipy.spatial.transform import Rotation
from fit_thumb_motion import ROOT, Trial, C, sha, smooth
from classify_thumb_trial_contacts import Context


NAMES = ['thumb_yaw','thumb_palmar','thumb_axial_pronation','thumb_mcp','thumb_ip',
         'target_mcp','target_pip','target_dip','target_mcp_yaw']
LOWER = np.array([-.25,0.,0.,0.,0.,0.,0.,0.,-.60])
UPPER = np.array([2.40,1.60,1.50,.95,.90,1.55,1.90,1.30,.30])


class Endpoint:
    def __init__(self, trial, pads, side, target, anatomy):
        self.trial,self.side,self.target=trial,side,target
        self.sign=1 if side=='L' else -1
        self.pads=[pads[side]['thumb'],pads[side][target]]
        self.rows=np.array([r['vertex_ids'] for r in self.pads],int)
        self.bary=np.array([r['barycentric'] for r in self.pads])
        self.metacarpal_axis=np.array(next(r for r in anatomy['sides'] if r['side']==side)['measuredMetacarpalAxisCmcToMcp'])
        self.pronation_sign=next(r for r in anatomy['sides'] if r['side']==side)['sourceJustifiedPronation']['sign']
        self.template=trial.mixer.sample_local('HandRanges',0.)

    def matrices(self, parameters):
        yaw,palmar,pronation,tmcp,tip,mcp,pip,dip,fyaw=parameters
        tr,q,scale=[v.copy() for v in self.template]
        names=self.trial.names;frames=self.trial.frames;side=self.side
        axis=lambda name:np.asarray(frames[name+'.'+side]['positive_flexion_axis_world'])
        q[names['Thumb1.'+side]]=(Rotation.from_rotvec([0,self.sign*yaw,0])*
            Rotation.from_rotvec(axis('Thumb1')*palmar)*
            Rotation.from_rotvec(self.metacarpal_axis*self.pronation_sign*pronation)).as_quat()
        q[names['Thumb2.'+side]]=Rotation.from_rotvec(axis('Thumb2')*tmcp).as_quat()
        q[names['Thumb3.'+side]]=Rotation.from_rotvec(axis('Thumb3')*tip).as_quat()
        digit=self.target.capitalize()
        q[names[digit+'1.'+side]]=(Rotation.from_rotvec([0,self.sign*fyaw,0])*
            Rotation.from_rotvec(axis(digit+'1')*mcp)).as_quat()
        q[names[digit+'2.'+side]]=Rotation.from_rotvec(axis(digit+'2')*pip).as_quat()
        q[names[digit+'3.'+side]]=Rotation.from_rotvec(axis(digit+'3')*dip).as_quat()
        _,world=self.trial.mixer.matrices(tr,q,scale)
        hand=Rotation.from_matrix(world[names['Hand.'+side],:3,:3])
        thumb=Rotation.from_matrix(world[names['Thumb1.'+side],:3,:3])
        angle=(hand.inv()*thumb).magnitude()
        helper=names['ThumbSupport.'+side]
        tr[helper]=self.trial.mixer.translation[helper]+thumb.inv().apply(hand.apply([0,-.0045*smooth(angle/.90),0]))
        local,world=self.trial.mixer.matrices(tr,q,scale)
        return tr,q,scale,local,world

    def pads_at(self, parameters):
        tr,q,scale,local,world=self.matrices(parameters)
        model=self.trial.model
        mats=world[model.skin['joints']]@model.ibm
        rows=self.rows.reshape(-1)
        blended=np.einsum('vk,vkij->vij',model.weights[rows],mats[model.joints[rows]])
        points=(np.einsum('vij,vj->vi',blended[:,:3,:3],model.pos[rows])+blended[:,:3,3]).reshape(2,3,3)
        centers=np.einsum('ij,ijk->ik',self.bary,points)
        normals=np.cross(points[:,1]-points[:,0],points[:,2]-points[:,0])
        lengths=np.linalg.norm(normals,axis=1)
        normals/=np.maximum(lengths[:,None],1e-15)
        return centers,normals,lengths

    def residual(self, parameters, seed):
        centers,normals,lengths=self.pads_at(parameters)
        # A declared one-millimetre pad gap avoids requesting mesh penetration.
        offset=centers[0]-centers[1]-.001*normals[1]
        return np.r_[offset*1000.,(normals[0]+normals[1])*20.,
                     .02*(parameters-seed)/(UPPER-LOWER),
                     np.maximum(0.,1e-9-lengths)*1e8]


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--out',type=Path,default=ROOT/'evidence/rig_v05/functional_thumb_opposition/endpoints_v01')
    args=parser.parse_args();args.out.mkdir(parents=True,exist_ok=True)
    if(args.out/'report.json').exists():raise FileExistsError(args.out/'report.json')
    candidate=ROOT/'local_rig/character1-slender-rig-v05.glb'
    weights=ROOT/'evidence/rig_v05/thumb_branch_field_fit/branch_partition_weights.npz'
    semantics=ROOT/'local_rig/repaired_rig_v03_correctives/semantics.json'
    pad_path=ROOT/'evidence/rig_v05/thumb_cmc_spherical_diagnosis/path_classification/report.json'
    anatomy_path=ROOT/'evidence/rig_v05/thumb_anatomy_diagnosis/thumb-branch-analysis.json'
    files=[candidate,weights,semantics,pad_path,anatomy_path]
    hashes={str(p.relative_to(ROOT)):sha(p)for p in files}
    assert sha(candidate)=='52898b634f51a273c98962fef30e7dfc6099b4b64e40ce1ab7eb697cd67bc838'
    assert sha(weights)=='65bed4e8b9c0a901a050af38381d1e51c9687b7bee67dd0ec2e4b767bbedaabe'
    pads=json.loads(pad_path.read_text())['sourcePadWitnesses']
    anatomy=json.loads(anatomy_path.read_text())
    trial=Trial(candidate,weights,semantics);context=Context(trial)
    report={'status':'FUNCTIONAL_SOURCE_PAD_ENDPOINT_TRIALS_NOT_APPROVED','inputSha256':hashes,
        'codeSha256':sha(__file__),'sourcePadWitnesses':pads,
        'parameterNames':NAMES,'authoredParameterBoundsRadians':[LOWER.tolist(),UPPER.tolist()],
        'rangeCaveat':'These are bounded offline fitting ranges. They do not certify biological joint limits or motion quality. All existing non-opposition probes, full closure and spread are preserved separately.',
        'desiredPadGapM':.001,'desiredOutwardNormalDot':-1.,
        'preserved':'Source positions/normals/UV/triangles, joint pivots, other side, all non-hand nodes, historical GLB and other clips unchanged. No export yet.',
        'endpoints':[]}
    for side in ['L','R']:
        for target in ['index','little']:
            started=time.monotonic();endpoint=Endpoint(trial,pads,side,target,anatomy)
            yaw=.65 if target=='index' else 1.65
            seeds=[np.array([yaw,.70,.70,.30,.20,1.05,1.15,.70,-.20]),
                   np.array([yaw,.95,.95,.50,.35,1.35,1.50,.95,-.40])]
            solves=[]
            for seed in seeds:
                fit=least_squares(endpoint.residual,seed,args=(seed,),bounds=(LOWER,UPPER),
                    max_nfev=250,ftol=1e-10,xtol=1e-10,gtol=1e-10,x_scale='jac')
                centers,normals,lengths=endpoint.pads_at(fit.x)
                error=np.linalg.norm(centers[0]-centers[1]-.001*normals[1])
                solves.append({'parametersRadians':fit.x.tolist(),'parametersDegrees':np.degrees(fit.x).tolist(),
                    'seedRadians':seed.tolist(),'solverStatus':int(fit.status),'solverMessage':fit.message,'nfev':fit.nfev,
                    'cost':float(fit.cost),'padGapM':float(np.linalg.norm(centers[0]-centers[1])),
                    'targetOffsetErrorM':float(error),'outwardNormalDot':float(normals[0]@normals[1]),
                    'padPositionsM':centers.tolist(),'padNormals':normals.tolist(),'padTriangleTwiceAreasM2':lengths.tolist()})
            chosen=min(solves,key=lambda r:r['cost']);parameters=np.array(chosen['parametersRadians'])
            tr,q,scale,local,world=endpoint.matrices(parameters)
            positions,normals=trial.mixer.skin(world)
            events,stats=C.scan(positions,trial.model.faces,trial.affected)
            folder=args.out/f'{side}_{target}';folder.mkdir(exist_ok=True)
            archive=folder/'virtual_endpoint.npz'
            np.savez_compressed(archive,positions=positions,normals=normals,translation=tr,rotation=q,scale=scale,local=local,global_matrices=world)
            row={'side':side,'target':target,'solves':solves,'selected':chosen,
                 'padKinematicGoalPassed':chosen['targetOffsetErrorM']<.0001 and chosen['outwardNormalDot']<-.99,
                 'events':list(events.values()),'statistics':stats,
                 'physicalEventContext':[context.event(e,positions)for e in events.values()],
                 'handEdgeStrain':trial.strain(positions),'poseArchive':str(archive.relative_to(ROOT)),
                 'poseSha256':sha(archive),'elapsedSeconds':time.monotonic()-started}
            (folder/'report.json').write_text(json.dumps(row,indent=2)+'\n')
            report['endpoints'].append({k:v for k,v in row.items()if k not in ['events','physicalEventContext']})
            report['endpoints'][-1]['eventCount']=len(events)
            report['endpoints'][-1]['fullReport']=str((folder/'report.json').relative_to(ROOT))
            (args.out/'report.partial.json').write_text(json.dumps(report,indent=2)+'\n')
            print(json.dumps({'side':side,'target':target,'padGoalPassed':row['padKinematicGoalPassed'],
                'gapM':chosen['padGapM'],'targetOffsetErrorM':chosen['targetOffsetErrorM'],'normalDot':chosen['outwardNormalDot'],
                'events':len(events),'parametersDegrees':chosen['parametersDegrees']}),flush=True)
    report['inputHashesUnchanged']=hashes=={str(p.relative_to(ROOT)):sha(p)for p in files}
    (args.out/'report.json').write_text(json.dumps(report,indent=2)+'\n')
    assert report['inputHashesUnchanged']


if __name__=='__main__':main()
