#!/usr/bin/env python3
"""Freeze the source-axis Little-side endpoint with same-source-point proof."""
import json
import numpy as np
from scipy.spatial.transform import Rotation
from fit_thumb_motion import ROOT,Trial,sha
from test_functional_thumb_paths import NamedHandSkin
from author_little_side_opposition import pad_measure


def main():
    base=ROOT/'evidence/rig_v05/functional_thumb_opposition';out=base/'little_side_opposition_v02';out.mkdir(exist_ok=True)
    if(out/'report.json').exists():raise FileExistsError(out/'report.json')
    source=base/'little_side_axis_controls/left_source_axis_pronation_1p5.npz';source_report=source.parent/'report.json'
    candidate=ROOT/'local_rig/character1-slender-rig-v05.glb';branch=ROOT/'evidence/rig_v05/thumb_branch_field_fit/branch_partition_weights.npz';semantics=ROOT/'local_rig/repaired_rig_v03_correctives/semantics.json'
    skinfolder=base/'finger_pip_volume/v02/half_angle';weights=skinfolder/'hand_weights_overlay.npz';contract=skinfolder/'helper_contract.json'
    trial=Trial(candidate,branch,semantics);skin=NamedHandSkin(trial,weights,contract)
    with np.load(source)as z:arrays={k:z[k].copy()for k in z.files}
    local,world=trial.mixer.matrices(arrays['translation'],arrays['rotation'],arrays['scale']);p,n=skin.evaluate(world)
    assert np.array_equal(p,arrays['positions'])and np.array_equal(n,arrays['normals'])and np.array_equal(world,arrays['global_matrices'])
    arrays['local']=local;archive=out/'both_hands_virtual_endpoint.npz';np.savez_compressed(archive,**arrays)
    pad_path=ROOT/'evidence/rig_v05/thumb_cmc_spherical_diagnosis/path_classification/report.json';pads=json.loads(pad_path.read_text())['sourcePadWitnesses']
    patches=json.loads((base/'endpoints_v02/source_pad_patches.json').read_text())
    _,restworld=trial.mixer.matrices(*trial.mixer.sample_local('HandRanges',0.));rest,_=skin.evaluate(restworld)
    measures=[]
    for side in ['L','R']:
        oldpoints=[];newpoints=[]
        for digit in ['thumb','little']:
            r=pads[side][digit];ids=np.array(r['vertex_ids']);b=np.array(r['barycentric']);oldpoints.append(b@rest[ids]);newpoints.append(b@p[ids])
        oldpoints,newpoints=np.array(oldpoints),np.array(newpoints);direction=oldpoints[1]-oldpoints[0];movement=newpoints[0]-oldpoints[0]
        hand,thumb=[trial.names[name+'.'+side]for name in ['Hand','Thumb1']]
        angle=(Rotation.from_matrix(world[hand,:3,:3]).inv()*Rotation.from_matrix(world[thumb,:3,:3])).magnitude()
        measures.append({'side':side,'sameSourcePadWitnesses':pads[side],'samePointsNeutralM':oldpoints.tolist(),'samePointsOpposedM':newpoints.tolist(),
            'samePointThumbDisplacementM':movement.tolist(),'samePointThumbDisplacementLengthM':float(np.linalg.norm(movement)),
            'movementProjectionTowardNeutralLittlePadM':float(movement@direction/np.linalg.norm(direction)),
            'samePointPadGapNeutralM':float(np.linalg.norm(oldpoints[0]-oldpoints[1])),'samePointPadGapOpposedM':float(np.linalg.norm(newpoints[0]-newpoints[1])),
            'closestSelectedPadCentroids':pad_measure(trial.model,p,patches,side),'netCmcHandAngleDegrees':float(np.degrees(angle)),
            'authoredThumbMcpFlexDegrees':float(np.degrees(.24)),'authoredThumbIpFlexDegrees':float(np.degrees(.12)),
            'sourceAxisPronationDegrees':float(np.degrees(1.5 if side=='L'else.85))})
    control=next(x for x in json.loads(source_report.read_text())['controls']if x['mode']=='left_source_axis_pronation_1p5')
    report={'status':'FROZEN_LITTLE_SIDE_ENDPOINT_REQUIRES_PATH_AND_INDEPENDENT_REVIEW','codeSha256':sha(__file__),
        'inputSha256':{str(x.relative_to(ROOT)):sha(x)for x in [source,source_report,candidate,branch,semantics,weights,contract,pad_path]},
        'archiveSha256':sha(archive),'poseExactlyMatchesScannedControl':True,'fullHandEventCount':control['eventCount'],'thumbMajorEventCount':control['thumbMajorEventCount'],
        'sourceAxisDecision':'Left source-axis pronation uses the same1.5rad range already successfully used in its functional Index endpoint. The pure CMC interpolation control retained all12 prior Left web events; this reorientation removed them. Right keeps the already-clear0.85rad source-axis rotation. No new support or source geometry change.',
        'sourceAppropriateIntent':'Meaningful opposition toward the Little-finger side with CMC rotation and segment flexion, measured reach and actual surface screening. No literal Little-pad contact is claimed. The prior failed touch solutions remain separate.',
        'samePointMotionEvidence':measures}
    (out/'report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps({'events':control['eventCount'],'thumbMajor':control['thumbMajorEventCount'],'samePoint':measures}),flush=True)


if __name__=='__main__':main()
