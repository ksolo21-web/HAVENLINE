#!/usr/bin/env python3
"""Independent source-row/name-remap checks of the Ring integration fixtures."""
from pathlib import Path
import copy
import json
import sys
import numpy as np
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'local_rig'))
import build_combined_candidate as B


def dense(j,w,count):
    result=np.zeros((len(j),count),np.float64)
    for slot in range(j.shape[1]):np.add.at(result,(np.arange(len(j)),j[:,slot]),w[:,slot])
    return result


def main():
    base=ROOT/'evidence/combined_builder_ring_contract/v01';out=base/'independent';out.mkdir(exist_ok=True)
    if(out/'report.json').exists():raise FileExistsError(out/'report.json')
    code=ROOT/'local_rig/build_combined_candidate.py';assert B.sha(code)=='8a63f1dd5ff59917f414ed108e5b33f7db3a45d80d9fcc84c6df8dc9335d157d'
    model=B.GLB(ROOT/'local_rig/character1-slender-rig-v05.glb');allowed=B.hand_domain(ROOT/'evidence/hand_weights/v02c/ownership.npz',model)
    reports=[]
    for label,manifest_name,payload in [('real','preapplied-real-inputs.json','preapplied-real-payload'),('synthetic','synthetic-helper-inputs.json','synthetic-helper-payload')]:
        manifest=json.loads((base/manifest_name).read_text());spec=copy.deepcopy(manifest['hand_overlay'])
        source_path=ROOT/spec['weights']['path'];contract_path=ROOT/spec['helper_contract']['path']
        assert B.sha(source_path)==spec['weights']['sha256']and B.sha(contract_path)==spec['helper_contract']['sha256']
        contract=json.loads(contract_path.read_text());spec['_loaded_contract']=contract
        with np.load(source_path)as z:source={k:z[k].copy()for k in z.files}
        with np.load(base/payload/'weights.npz')as z:target={k:z[k].copy()for k in z.files}
        sn=source['joint_names'].tolist();tn=target['joint_names'].tolist();mask=source['accessor_row_mask']
        mapping=np.array([tn.index(name)for name in sn]);expected=mapping[source['joints']]
        packed_j=np.array_equal(target['joints'][mask],expected[mask]);packed_w=np.array_equal(target['weights'][mask],source['weights'][mask])
        assert packed_j and packed_w
        assert np.array_equal(source['selected_positions'],model.pos[np.flatnonzero(mask)])
        actual=dense(target['joints'],target['weights'],len(tn));group=contract['right_ring_profile']['chain_mass_joint_names'];total=actual[:,[tn.index(n)for n in group]].sum(1)
        residual=float(np.abs(total-source['right_ring_total_after_helpers']).max());assert residual==0
        recipe=contract['transforms'];before_j,before_w=target['joints'].copy(),target['weights'].copy()
        j,w,policy=B.ring_policy(manifest,target['joints'],target['weights'],tn,model.pos,allowed,spec,recipe,B.Inputs())
        assert np.array_equal(j,before_j)and np.array_equal(w,before_w)
        attempted={'right_ring_partition':{'mode':'apply_040_024','landmarks':manifest['right_ring_partition']['landmarks']}}
        rejected=[]
        for case,s in [('duplicate_apply',copy.deepcopy(spec))]+([('live_helper_without_claim',copy.deepcopy(spec))]if label=='synthetic'else[]):
            if case=='live_helper_without_claim':s['_loaded_contract'].pop('right_ring_profile');s['_loaded_contract'].pop('right_ring_partition',None)
            try:B.ring_policy(attempted,j,w,tn,model.pos,allowed,s,recipe,B.Inputs())
            except ValueError as error:rejected.append({'case':case,'message':str(error)})
            else:raise AssertionError('Unsafe Ring repartition was accepted')
        live=[]
        for name in group:
            if name not in ['Ring1.R','Ring2.R','Ring3.R']:
                live.append({'name':name,'rowsWithMass':int((actual[:,tn.index(name)]>0).sum()),'maximumMass':float(actual[:,tn.index(name)].max())})
        reports.append({'fixture':label,'sourceJointCount':len(sn),'assembledJointCount':len(tn),'handRows':int(mask.sum()),
            'handPackedJointEntriesExactAfterNameRemap':packed_j,'handPackedWeightEntriesExact':packed_w,
            'sourceSelectedPositionRowsExact':True,'completeRingAndHelperMassResidual':residual,'liveHelpers':live,
            'policyReturnPackedEntriesExact':True,'unsafeActionsRejected':rejected,
            'sourceWeightsSha256':B.sha(source_path),'assembledWeightsSha256':B.sha(base/payload/'weights.npz'),
            'helperContractSha256':B.sha(contract_path),'manifestSha256':B.sha(base/manifest_name)})
    report={'status':'INDEPENDENT_BUILDER_MECHANICS_PASS_NOT_CHARACTER_APPROVAL','codeSha256':B.sha(__file__),'builderSha256':B.sha(code),'fixtures':reports,
        'scope':'Read-only verification of the actual source-row skins and assembled payloads, including Ring-derived helper mass and direct unsafe duplicate application rejection. No GLB/model export, quality score or hand-motion approval.'}
    (out/'report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report,indent=2))


if __name__=='__main__':main()
