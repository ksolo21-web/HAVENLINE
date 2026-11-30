#!/usr/bin/env python3
"""Measure actual contact-patch movement from the frozen finger PIP helpers."""
import json
import numpy as np
from fit_thumb_motion import ROOT,Trial,sha
from test_functional_thumb_paths import NamedHandSkin,endpoint


def measures(p,faces):
    tri=p[faces];center=tri.mean(1);normal=np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0]);normal/=np.linalg.norm(normal,axis=1,keepdims=True)
    return {'centersM':center.tolist(),'geometricNormals':normal.tolist(),
        'padGapM':float(np.linalg.norm(center[0]-center[1])),
        'targetOffsetErrorM':float(np.linalg.norm(center[0]-center[1]-.001*normal[1])),
        'outwardNormalDot':float(normal[0]@normal[1])}


def main():
    root=ROOT/'evidence/rig_v05/functional_thumb_opposition';out=root/'pip_v02_contact_retest';out.mkdir(exist_ok=True)
    if(out/'report.json').exists():raise FileExistsError(out/'report.json')
    candidate=ROOT/'local_rig/character1-slender-rig-v05.glb';branch=ROOT/'evidence/rig_v05/thumb_branch_field_fit/branch_partition_weights.npz';semantics=ROOT/'local_rig/repaired_rig_v03_correctives/semantics.json'
    before=root/'integration_hand_base_v02';after=root/'finger_pip_volume/v02/half_angle'
    trial=Trial(candidate,branch,semantics)
    skins=[NamedHandSkin(trial,d/'hand_weights_overlay.npz',d/'helper_contract.json')for d in [before,after]]
    files=[candidate,branch,semantics]+[d/f for d in [before,after]for f in ['hand_weights_overlay.npz','helper_contract.json']]
    report={'status':'UNCHANGED_MOTION_CONTACT_PATCH_RETEST_NOT_APPROVAL','inputSha256':{str(p.relative_to(ROOT)):sha(p)for p in files},'codeSha256':sha(__file__),'cases':[]}
    for case in ['index','grip']:
        goal,_=endpoint(trial,case);local,world=trial.mixer.matrices(*goal);posed=[s.evaluate(world)[0]for s in skins]
        for side in ['L','R']:
            if case=='index':
                p=root/f'endpoints_v02/{side}_index/report.json';faces=json.loads(p.read_text())['selected']['selectedPatchFaces']
            else:
                p=root/'relaxed_fist_exposed_surface/report.json';faces=next(x for x in json.loads(p.read_text())['sides']if x['side']==side)['selected']['padFaces']
            triangles=trial.model.faces[np.array(faces)];old,new=[measures(v,triangles)for v in posed]
            row={'case':case,'side':side,'selectedFaceIds':faces,'before':old,'after':new,
                'centerDisplacementsM':np.linalg.norm(np.array(new['centersM'])-old['centersM'],axis=1).tolist(),
                'largestPatchVertexMovementM':float(np.linalg.norm(posed[1][triangles]-posed[0][triangles],axis=2).max()),
                'endpointDefinitionSha256':sha(p)}
            report['cases'].append(row);print(json.dumps(row),flush=True)
    (out/'report.json').write_text(json.dumps(report,indent=2)+'\n')


if __name__=='__main__':main()
