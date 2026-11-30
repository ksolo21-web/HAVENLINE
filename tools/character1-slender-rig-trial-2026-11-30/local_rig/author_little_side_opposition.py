#!/usr/bin/env python3
"""A source-appropriate Little-side opposition diagnostic, without touch claim.

HD5 asks movement toward the Little-finger side, CMC rotation, segment flexion
and clearance. This authored pose uses measured source axes, coupled partial
finger curl and no MCP adduction. Its actual pad gap and all surface events
are recorded; it does not relabel the rejected literal-contact solutions.
"""
import json
import numpy as np
from scipy.spatial.transform import Rotation
from fit_thumb_motion import ROOT,Trial,C,sha
from fit_functional_thumb_opposition_v02 import PatchEndpoint
from test_functional_thumb_paths import NamedHandSkin
from classify_thumb_trial_contacts import Context


def pad_measure(model,p,patches,side):
    allcenters=[];allnormals=[];ids=[]
    for digit in ['thumb','little']:
        faces=np.array(patches[side][digit]['finalFaceIds'],int);tri=p[model.faces[faces]]
        n=np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0]);n/=np.linalg.norm(n,axis=1,keepdims=True)
        allcenters.append(tri.mean(1));allnormals.append(n);ids.append(faces)
    a,b=allcenters;dist=np.linalg.norm(a[:,None]-b[None],axis=2);i,j=np.unravel_index(int(np.argmin(dist)),dist.shape)
    return {'selectedFaceIds':[int(ids[0][i]),int(ids[1][j])],'padCentroidsM':[a[i].tolist(),b[j].tolist()],
        'minimumSelectedPadCentroidGapM':float(dist[i,j]),'normalDot':float(allnormals[0][i]@allnormals[1][j]),
        'definition':'Minimum centroid gap among the explicit actual source palmar pad-face patches; not a literal-contact claim or minimum whole-surface clearance.'}


def main():
    base=ROOT/'evidence/rig_v05/functional_thumb_opposition';out=base/'little_side_opposition_v01';out.mkdir(exist_ok=True)
    if(out/'report.json').exists():raise FileExistsError(out/'report.json')
    candidate=ROOT/'local_rig/character1-slender-rig-v05.glb';branch=ROOT/'evidence/rig_v05/thumb_branch_field_fit/branch_partition_weights.npz';semantics=ROOT/'local_rig/repaired_rig_v03_correctives/semantics.json'
    folder=base/'finger_pip_volume/v02/half_angle';weights=folder/'hand_weights_overlay.npz';contract=folder/'helper_contract.json'
    pad_path=ROOT/'evidence/rig_v05/thumb_cmc_spherical_diagnosis/path_classification/report.json';anatomy_path=ROOT/'evidence/rig_v05/thumb_anatomy_diagnosis/thumb-branch-analysis.json';patch_path=base/'endpoints_v02/source_pad_patches.json'
    files=[candidate,branch,semantics,weights,contract,pad_path,anatomy_path,patch_path];hashes={str(p.relative_to(ROOT)):sha(p)for p in files}
    trial=Trial(candidate,branch,semantics);skin=NamedHandSkin(trial,weights,contract);context=Context(trial);context.joint_names=skin.names
    trial.model.joints,trial.model.weights=skin.ji,skin.ww
    pads=json.loads(pad_path.read_text())['sourcePadWitnesses'];anatomy=json.loads(anatomy_path.read_text());patches=json.loads(patch_path.read_text())
    common=1.4;parameters=np.array([1.1,.65,.85,.24,.12,.45*common,.48*common,.30*common,0.,common])
    tr,q,scale=trial.mixer.sample_local('HandRanges',0.);before=[x.copy()for x in [tr,q,scale]]
    for side in ['L','R']:
        endpoint=PatchEndpoint(trial,pads,side,'little',anatomy,patches);tt,qq,ss,_,_=endpoint.matrices(parameters)
        ids=[trial.names[f'{digit}{k}.{side}']for digit in ['Thumb','Index','Middle','Ring','Little']for k in [1,2,3]]
        tr[ids],q[ids],scale[ids]=tt[ids],qq[ids],ss[ids]
    local,world=trial.mixer.matrices(tr,q,scale);p,n=skin.evaluate(world);_,restworld=trial.mixer.matrices(*before);rest,_=skin.evaluate(restworld)
    events,stats=C.scan(p,trial.model.faces,trial.affected);es=list(events.values())
    thumb=np.array([name.startswith('Thumb')for name in skin.names]);mass=np.where(thumb[skin.ji],skin.ww,0).sum(1);major=mass[trial.model.faces].max(1)>.1
    te=[e for e in es if major[[e['face_a'],e['face_b']]].any()]
    archive=out/'both_hands_virtual_endpoint.npz';np.savez_compressed(archive,positions=p,normals=n,translation=tr,rotation=q,scale=scale,local=local,global_matrices=world)
    measures=[]
    for side in ['L','R']:
        old=pad_measure(trial.model,rest,patches,side);new=pad_measure(trial.model,p,patches,side)
        target0=np.array(old['padCentroidsM'][1])-np.array(old['padCentroidsM'][0]);thumb_motion=np.array(new['padCentroidsM'][0])-old['padCentroidsM'][0]
        hand,thumbnode=[trial.names[name+'.'+side]for name in ['Hand','Thumb1']]
        rotation=(Rotation.from_matrix(world[hand,:3,:3]).inv()*Rotation.from_matrix(world[thumbnode,:3,:3])).magnitude()
        measures.append({'side':side,'neutralPadGap':old,'oppositionPadGap':new,'thumbPadCentroidDisplacementM':thumb_motion.tolist(),
            'projectionOfThumbMotionTowardOriginalLittlePadM':float(thumb_motion@target0/np.linalg.norm(target0)),
            'cmcRelativeHandRotationDegrees':float(np.degrees(rotation)),'thumbMcpFlexDegrees':float(np.degrees(parameters[3])),'thumbIpFlexDegrees':float(np.degrees(parameters[4]))})
    report={'status':'MEANINGFUL_LITTLE_SIDE_OPPOSITION_ENDPOINT_PENDING_REVIEW','inputSha256':hashes,'codeSha256':sha(__file__),
        'parametersRadians':parameters.tolist(),'parameterDegreesFirstNine':np.degrees(parameters[:9]).tolist(),'neighborCommonCurl':common,
        'intent':'Direction toward Little-side with measured CMC rotation, MCP/IP flexion and coherent neighboring-finger partial curl; literal pad touch is not requested or claimed. Full individual finger ranges and full fist closure remain separate unchanged diagnostic requirements.',
        'eventCount':len(es),'thumbMajorEventCount':len(te),'events':es,'thumbPhysicalContext':[context.event(e,p)for e in te],
        'statistics':stats,'handEdgeStrain':trial.strain(p),'padMotionMeasures':measures,'archiveSha256':sha(archive)}
    (out/'report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps({'events':len(es),'thumbMajor':len(te),'padMotion':measures}),flush=True)


if __name__=='__main__':main()
