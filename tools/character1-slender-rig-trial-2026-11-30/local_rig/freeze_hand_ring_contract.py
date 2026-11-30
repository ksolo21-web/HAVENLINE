#!/usr/bin/env python3
"""Add an explicit Ring-before-support proof to the frozen hand input."""
import hashlib
import json
import numpy as np
from fit_thumb_motion import ROOT,sha


def totals(z,names):
    ids=[names.index(f'Ring{k}.R')for k in [1,2,3]]
    return np.where(np.isin(z['joints'],ids),z['weights'].astype(float),0).sum(1)


def main():
    base=ROOT/'evidence/rig_v05/functional_thumb_opposition'
    source=base/'integration_hand_base_v01';out=base/'integration_hand_base_v02';out.mkdir(exist_ok=True)
    if(out/'helper_contract.json').exists():raise FileExistsError(out/'helper_contract.json')
    beforepath=base/'index_dip_sampled_support/samples_3/hand_weights_overlay.npz';afterpath=source/'hand_weights_overlay.npz'
    with np.load(afterpath)as z:arrays={k:z[k].copy()for k in z.files}
    names=arrays['joint_names'].tolist()
    with np.load(beforepath)as z:before=totals(z,names)
    after=totals(arrays,names)
    arrays['right_ring_total_before_partition']=before
    arrays['right_ring_total_after_partition']=after
    arrays['right_ring_total_after_helpers']=after.copy()
    weights=out/'hand_weights_overlay.npz';np.savez_compressed(weights,**arrays)
    contract=json.loads((source/'helper_contract.json').read_text());landmarks=ROOT/'evidence/anatomy_fit/hand-landmarks-and-webs.json'
    contract['weightsSha256']=sha(weights)
    contract['right_ring_profile']={'status':'APPLIED_BEFORE_HELPER_REDISTRIBUTION','chain_joints':[f'Ring{k}.R'for k in [1,2,3]],
        'profile':{'kind':'linear_cumulative_1_minus_pip_pip_minus_dip_dip','pip_width_m':.040,'dip_width_m':.024,'distal_core_start_m':.75775,'axis':'outward_source_x'},
        'landmarks_sha256':sha(landmarks),'chain_mass_joint_names':[f'Ring{k}.R'for k in [1,2,3]],
        'chain_total_proof':{'before_partition_key':'right_ring_total_before_partition','after_partition_key':'right_ring_total_after_partition','after_helpers_key':'right_ring_total_after_helpers',
            'array_sha256':{k:hashlib.sha256(arrays[k].tobytes()).hexdigest()for k in ['right_ring_total_before_partition','right_ring_total_after_partition','right_ring_total_after_helpers']},
            'row_order':'Exact repaired/v05 source accessor order','rows':len(after),'dtype':'float64 sums of actual packed float32 weights',
            'maximum_partition_rounding_residual':float(np.abs(before-after).max()),'before_partition_weights_sha256':sha(beforepath)},
        'integration_rule':'No Ring1/2/3 repartition may run after Ring-derived helper mass is introduced. Subsequent named PIP support must preserve the recorded total and extend chain_mass_joint_names.'}
    (out/'helper_contract.json').write_text(json.dumps(contract,indent=2)+'\n')
    report={'status':'FROZEN_NAMED_HAND_INPUT_FOR_PIP_SUPPORTS','codeSha256':sha(__file__),
        'inputs':{str(p.relative_to(ROOT)):sha(p)for p in [beforepath,afterpath,source/'helper_contract.json',landmarks]},
        'outputs':{'weights':sha(weights),'contract':sha(out/'helper_contract.json')},
        'geometry_skin_and_names_same_as_v01':all(np.array_equal(arrays[k],np.load(afterpath)[k])for k in ['joints','weights','joint_names','accessor_row_mask','selected_positions']),
        'maximumRingTotalRounding':float(np.abs(before-after).max()),'joint_count':len(names),'hand_rows':int(arrays['accessor_row_mask'].sum()),
        'qualityStatus':'No whole-hand approval; pending finger PIP supports, full motion and combined review.'}
    (out/'report.json').write_text(json.dumps(report,indent=2)+'\n');assert report['geometry_skin_and_names_same_as_v01'];print(json.dumps(report['outputs']),flush=True)


if __name__=='__main__':main()
