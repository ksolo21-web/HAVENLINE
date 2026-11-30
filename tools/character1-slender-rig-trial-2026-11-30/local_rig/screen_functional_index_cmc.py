#!/usr/bin/env python3
"""Re-test CMC skinning only on actual successful source-pad Index endpoints.

The endpoint motion, target digit and other finger posture are immutable.
This isolates CMC deformation from the rejected historical opposition path.
"""
from pathlib import Path
import json
import numpy as np
from scipy.spatial.transform import Rotation
from fit_thumb_motion import ROOT,Trial,C,sha
from fit_thumb_corrected_cmc import build_weights
from diagnose_thumb_cmc_spherical import SphericalCmc
from classify_thumb_trial_contacts import Context


def main():
    out=ROOT/'evidence/rig_v05/functional_thumb_opposition/index_cmc_screen'
    out.mkdir(parents=True,exist_ok=True)
    if(out/'report.json').exists():raise FileExistsError(out/'report.json')
    candidate=ROOT/'local_rig/character1-slender-rig-v05.glb'
    weights=ROOT/'evidence/rig_v05/thumb_branch_field_fit/branch_partition_weights.npz'
    semantics=ROOT/'local_rig/repaired_rig_v03_correctives/semantics.json'
    trial=Trial(candidate,weights,semantics)
    old_ji,old_ww=trial.model.joints.copy(),trial.model.weights.copy()
    new_ji,new_ww,metrics=build_weights(trial.model,weights)
    originals={str(p.relative_to(ROOT)):sha(p)for p in [candidate,weights,semantics]}
    sphere=SphericalCmc(trial);context=Context(trial);records=[]
    for side in ['L','R']:
        path=ROOT/f'evidence/rig_v05/functional_thumb_opposition/endpoints_v02/{side}_index/virtual_endpoint.npz'
        report_path=path.parent/'report.json';prior=json.loads(report_path.read_text())
        with np.load(path)as z:
            tr,q,scale=[z[k].copy()for k in ['translation','rotation','scale']]
            positions=z['positions'].copy();original_world=z['global_matrices'].copy()
        assert np.array_equal(trial.mixer.matrices(tr,q,scale)[1],original_world)
        trial.model.joints,trial.model.weights=old_ji.copy(),old_ww.copy()
        old_sampler=trial.mixer.sample_local
        trial.mixer.sample_local=lambda clip,t:(tr.copy(),q.copy(),scale.copy())
        spherical=sphere.evaluate('HandRanges',0.)
        trial.mixer.sample_local=old_sampler
        for mode in ['pure_spherical','half_angle']:
            if mode=='pure_spherical':
                trial.model.joints,trial.model.weights=old_ji.copy(),old_ww.copy()
                p,n=spherical[:2];world=spherical[3]
                mechanics=spherical[4]
            else:
                trial.model.joints,trial.model.weights=new_ji.astype(np.int64),new_ww.copy()
                tt,qq=tr.copy(),q.copy()
                for ss in ['L','R']:
                    h,t,s=[trial.names[k+'.'+ss]for k in ['Hand','Thumb1','ThumbSupport']]
                    hand=Rotation.from_matrix(original_world[h,:3,:3]);thumb=Rotation.from_matrix(original_world[t,:3,:3])
                    middle=hand*Rotation.from_rotvec((hand.inv()*thumb).as_rotvec()*.5)
                    qq[s]=(thumb.inv()*middle).as_quat();tt[s]=trial.mixer.translation[s]
                _,world=trial.mixer.matrices(tt,qq,scale);p,n=trial.mixer.skin(world)
                mechanics=metrics
            events,stats=C.scan(p,trial.model.faces,trial.affected)
            folder=out/f'{side}_{mode}';folder.mkdir(exist_ok=True)
            np.savez_compressed(folder/'virtual_pose.npz',positions=p,normals=n)
            patch_ids=np.asarray(prior['selected']['selectedPatchFaces'])
            pt=p[trial.model.faces[patch_ids]];centers=pt.mean(1)
            nn=np.cross(pt[:,1]-pt[:,0],pt[:,2]-pt[:,0]);nn/=np.linalg.norm(nn,axis=1,keepdims=True)
            row={'side':side,'mode':mode,'endpointInputSha256':sha(path),'endpointReportSha256':sha(report_path),
                 'eventCount':len(events),'events':list(events.values()),'statistics':stats,
                 'mechanics':mechanics,'physicalEventContext':[context.event(e,p)for e in events.values()],
                 'padGapM':float(np.linalg.norm(centers[0]-centers[1])),
                 'targetOffsetErrorM':float(np.linalg.norm(centers[0]-centers[1]-.001*nn[1])),
                 'outwardNormalDot':float(nn[0]@nn[1]),'maximumSurfaceDisplacementM':float(np.linalg.norm(p-positions,axis=1).max()),
                 'handEdgeStrain':trial.strain(p),'poseSha256':sha(folder/'virtual_pose.npz')}
            (folder/'report.json').write_text(json.dumps(row,indent=2)+'\n');records.append(row)
            print(json.dumps({k:row[k]for k in ['side','mode','eventCount','padGapM','targetOffsetErrorM','outwardNormalDot']}),flush=True)
    report={'status':'SUCCESSFUL_PAD_ENDPOINT_CMC_CONTROLS_NOT_APPROVED','inputSha256':originals,'codeSha256':sha(__file__),
        'records':[{k:v for k,v in row.items()if k not in ['events','physicalEventContext']}for row in records],
        'inputHashesUnchanged':originals=={str(p.relative_to(ROOT)):sha(p)for p in [candidate,weights,semantics]}}
    (out/'report.json').write_text(json.dumps(report,indent=2)+'\n')
    assert report['inputHashesUnchanged']


if __name__=='__main__':main()
