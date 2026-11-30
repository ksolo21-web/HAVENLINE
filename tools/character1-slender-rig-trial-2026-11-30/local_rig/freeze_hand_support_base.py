#!/usr/bin/env python3
"""Freeze named CMC/DIP supports and Right Ring partition before PIP supports.

This is an integration input, not a quality-approved rig. The builder may use
only the declared hand rows; a subsequent Ring repartition is forbidden.
"""
from pathlib import Path
import hashlib
import json
import numpy as np
from fit_thumb_motion import ROOT,GLB,sha
from build_combined_candidate import apply_ring_partition,dense


def main():
    base=ROOT/'evidence/rig_v05/functional_thumb_opposition'
    source=base/'index_dip_sampled_support/samples_3';out=base/'integration_hand_base_v01';out.mkdir(exist_ok=True)
    if(out/'helper_contract.json').exists():raise FileExistsError(out/'helper_contract.json')
    candidate=ROOT/'local_rig/character1-slender-rig-v05.glb';model=GLB(candidate)
    oldw=source/'hand_weights_overlay.npz';oldc=source/'helper_contract.json'
    rigpath=ROOT/'local_rig/repaired_rig_v03_correctives/rig.json';landmarkpath=ROOT/'evidence/anatomy_fit/hand-landmarks-and-webs.json'
    with np.load(oldw)as z:
        ji=z['joints'].copy();ww=z['weights'].copy();names=z['joint_names'].tolist();mask=z['accessor_row_mask'].copy()
    before_j,before_w=ji.copy(),ww.copy();before=dense(ji,ww,len(names))
    ji,ww,ring=apply_ring_partition(ji,ww,names,model.pos,mask,json.loads(landmarkpath.read_text()))
    after=dense(ji,ww,len(names));ringids=[names.index(f'Ring{k}.R')for k in [1,2,3]]
    foreign=sorted(set(range(len(names)))-set(ringids));changed=np.any(after!=before,axis=1)
    assert np.array_equal(before[:,foreign],after[:,foreign])
    assert not changed[~mask].any()
    assert np.array_equal(ji[~mask],before_j[~mask])and np.array_equal(ww[~mask],before_w[~mask])
    weightpath=out/'hand_weights_overlay.npz'
    np.savez_compressed(weightpath,joints=ji,weights=ww,joint_names=np.array(names),accessor_row_mask=mask,
        selected_rows=np.flatnonzero(mask),selected_joints=ji[mask],selected_weights=ww[mask],selected_positions=model.pos[mask])
    contract=json.loads(oldc.read_text());rig=json.loads(rigpath.read_text());rest={r['name']:r['rest_translation']for r in rig['joints']}
    corrections=[]
    for item in contract['added_joints']:
        recipe=next(r for r in contract['transforms']if r['target']==item['name']);anchor=recipe['anchor']
        original=item['rest_translation'];item['rest_translation']=rest[anchor]
        corrections.append({'name':item['name'],'anchor':anchor,'priorInverseBindRoundoffM':float(np.linalg.norm(np.array(original)-rest[anchor])),'exactAuthoredAnchor':True})
    contract.update(status='FROZEN_INTEGRATION_INPUT_NOT_WHOLE_HAND_APPROVAL',weightsSha256=sha(weightpath),
        geometryBasisSha256='fb5ad2c0146b768908c5829c7520c8eba19f11bdf00afe0f31b463f0fef85929',
        allSourcePositionRowsSha256=hashlib.sha256(model.pos.tobytes()).hexdigest(),
        selectedPositionRowsSha256=hashlib.sha256(model.pos[mask].tobytes()).hexdigest(),
        right_ring_partition={'already_applied':True,'profile':'Right Ring only cumulative linear PIP40mm/DIP24mm; existing per-digit mass retained',
            'must_precede_ring_support_distribution':True,'forbid_duplicate_post_helper_repartition':True,'report':ring},
        authoredAnchorCorrections=corrections,
        qualityScope='CMC proposal and IndexDIPMid.L geometry controls only. Critic found the five tiny local Index cap remnants nonblocking at inspected endpoints. Other finger PIP folds, Little reach, full motion and combined export remain unapproved.')
    (out/'helper_contract.json').write_text(json.dumps(contract,indent=2)+'\n')
    report={'status':'FROZEN_HAND_BASE_READY_FOR_NAMED_PIP_OVERLAY','inputSha256':{str(p.relative_to(ROOT)):sha(p)for p in [candidate,oldw,oldc,rigpath,landmarkpath]},
        'codeSha256':sha(__file__),'ringPartitionCodeSha256':sha(ROOT/'local_rig/build_combined_candidate.py'),
        'outputs':{'weights':sha(weightpath),'contract':sha(out/'helper_contract.json')},'jointNames':names,
        'changedRingRows':int(changed.sum()),'unchangedForeignJointColumnsExact':True,'outsideHandPackedRowsExact':True,
        'rightRingMassMaxRounding':float(np.abs(before[:,ringids].sum(1)-after[:,ringids].sum(1)).max()),'ringReport':ring,'authoredAnchorCorrections':corrections}
    (out/'report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report['outputs']),flush=True)


if __name__=='__main__':main()
