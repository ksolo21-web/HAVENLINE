#!/usr/bin/env python3
"""Freeze reviewed MCP packed bytes with ordered, fractional Ring bookkeeping.

No source geometry, motion, existing diagnostic array, or positive skin weight
is changed. The output adds proof arrays and a named-helper contract only.
"""
from pathlib import Path
import argparse
import copy
import hashlib
import json
import sys
import numpy as np

ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'pipeline_tools/deps'))
from render_glb import GLB
BASE=ROOT/'evidence/rig_v05/functional_thumb_opposition'
PIP=BASE/'finger_pip_volume/v02/half_angle'
ACT=BASE/'web_activation/v02'
MCP=BASE/'finger_mcp_volume/v03_exact_packing'


def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()


def ah(a):return hashlib.sha256(np.ascontiguousarray(a).tobytes()).hexdigest()


def read_arrays(path):
    with np.load(path,allow_pickle=False)as z:return{k:z[k].copy()for k in z.files}


def write(path,data):Path(path).write_text(json.dumps(data,indent=2,allow_nan=False)+'\n')


def desc(path):return{'path':str(path.relative_to(ROOT)),'sha256':sha(path)}


def derive_coefficients(names,transforms,chain):
    table={t['target']:t for t in transforms};assert len(table)==len(transforms)
    known=set(names);seeds=set(chain);memo={}
    def visit(name,stack=()):
        if name in memo:return memo[name]
        if name in stack:raise ValueError('Helper dependency cycle: '+str(stack+(name,)))
        if name not in known:raise ValueError('Unknown helper driver: '+name)
        if name in seeds:value=1.
        elif name in table:
            t=table[name];f=float(t['fraction']);assert 0<=f<=1
            value=(1-f)*visit(t['first'],stack+(name,))+f*visit(t['last'],stack+(name,))
        else:value=0.
        memo[name]=value;return value
    return np.array([visit(n)for n in names],dtype=np.float64)


def total(arrays,coefficients):
    return np.sum(arrays['weights'].astype(np.float64)*coefficients[arrays['joints']],axis=1,dtype=np.float64)


def main():
    ap=argparse.ArgumentParser(description=__doc__);ap.add_argument('--out',type=Path,default=BASE/'integration_hand_mcp_v03');args=ap.parse_args()
    out=args.out.resolve();out.mkdir(parents=True,exist_ok=True)
    if any((out/n).exists()for n in ['hand_weights_overlay.npz','helper_contract.json','report.json']):raise FileExistsError(out)
    source=ROOT/'local_rig/character1-slender-rig-v05.glb';rigpath=ROOT/'local_rig/repaired_rig_v03_correctives/rig.json'
    landmarks=ROOT/'evidence/anatomy_fit/hand-landmarks-and-webs.json'
    actcode=ROOT/'local_rig/fit_web_activation.py';mcpcode=ROOT/'local_rig/fit_finger_mcp_volume.py'
    review=ROOT/'critic_evidence/rig_v05/mcp_web_v03_component_review/review-checkpoint.json'
    paths=[source,rigpath,landmarks,PIP/'hand_weights_overlay.npz',PIP/'helper_contract.json',ACT/'diagnostic_weights.npz',ACT/'diagnostic_input/helper_contract.json',ACT/'report.json',ACT/'construction.json',actcode,MCP/'diagnostic_weights.npz',MCP/'diagnostic_helpers.json',MCP/'report.json',MCP/'construction.json',mcpcode,review]
    hashes={str(p.relative_to(ROOT)):sha(p)for p in paths}
    expected={str(MCP/'diagnostic_weights.npz'):'8c659f444f2ad076c8bf08f2745b3941f18569dc88a7ecf4f1e2fe05110693da',str(MCP/'diagnostic_helpers.json'):'c9e30fbb13d231db54a008a06e8d8fe21ac2b7e7a1eb9a299fc2646051d0de2b',str(PIP/'hand_weights_overlay.npz'):'e4299dcc9b0924400498583ea544096508e5f7e860fe0e921fe014ef95906eb3',str(source):'52898b634f51a273c98962fef30e7dfc6099b4b64e40ce1ab7eb697cd67bc838'}
    for p,h in expected.items():assert sha(p)==h,p
    prior=read_arrays(PIP/'hand_weights_overlay.npz');activation=read_arrays(ACT/'diagnostic_weights.npz');frozen=read_arrays(MCP/'diagnostic_weights.npz');arrays={k:v.copy()for k,v in frozen.items()}
    contract=json.loads((PIP/'helper_contract.json').read_text());helpers=json.loads((MCP/'diagnostic_helpers.json').read_text())
    activation_report=json.loads((ACT/'report.json').read_text());mcp_report=json.loads((MCP/'report.json').read_text())
    assert activation_report['input_weights_sha256']==sha(PIP/'hand_weights_overlay.npz')
    assert activation_report['input_contract_sha256']==sha(PIP/'helper_contract.json')
    assert activation_report['code_sha256']==sha(actcode)
    assert mcp_report['input_weights_sha256']==sha(ACT/'diagnostic_weights.npz')
    assert mcp_report['input_contract_sha256']==sha(ACT/'diagnostic_input/helper_contract.json')
    assert mcp_report['code_sha256']==sha(mcpcode)
    model=GLB(source);names=arrays['joint_names'].tolist();mask=arrays['accessor_row_mask'];assert mask.dtype==np.bool_
    assert np.array_equal(arrays['selected_rows'],np.flatnonzero(mask))
    assert np.array_equal(arrays['selected_positions'],model.pos[mask])
    assert np.array_equal(arrays['selected_joints'],arrays['joints'][mask])and np.array_equal(arrays['selected_weights'],arrays['weights'][mask])
    assert np.array_equal(prior['accessor_row_mask'],mask)and np.array_equal(activation['accessor_row_mask'],mask)
    assert names[:len(activation['joint_names'])]==activation['joint_names'].tolist()
    assert np.array_equal(arrays['joints'][~mask],prior['joints'][~mask])and np.array_equal(arrays['weights'][~mask],prior['weights'][~mask])
    assert ah(model.pos)==contract['allSourcePositionRowsSha256']and ah(model.pos[mask])==contract['selectedPositionRowsSha256']
    rest={j['name']:np.array(j['rest_translation'],float)for j in json.loads(rigpath.read_text())['joints']}
    transforms={t['target']:t for t in helpers['transforms']};anchor_proof=[]
    for j in helpers['added_joints']:
        t=transforms[j['name']];res=float(np.linalg.norm(np.asarray(j['rest_translation'])-rest[t['anchor']]))
        assert res<1e-10 and j['rest_rotation']==[0,0,0,1]and j['rest_scale']==[1,1,1]
        assert j['name']in names and j['parent']in names
        anchor_proof.append({'name':j['name'],'anchor':t['anchor'],'authoredRestPivotResidualM':res})
    profile=copy.deepcopy(contract['right_ring_profile']);proof=profile['chain_total_proof'];chain=profile['chain_joints'];assert profile['landmarks_sha256']==sha(landmarks)
    oldcoeff=derive_coefficients(prior['joint_names'].tolist(),contract['transforms'],chain)
    actcoeff=derive_coefficients(activation['joint_names'].tolist(),contract['transforms'],chain)
    newcoeff=derive_coefficients(names,helpers['transforms'],chain)
    positive={n:float(v)for n,v in zip(names,newcoeff)if v>0}
    assert positive=={'Ring1.R':1.,'Ring2.R':1.,'Ring3.R':1.,'RingMCPMid.R':.5}
    before_key=proof['before_partition_key'];partition_key=proof['after_partition_key'];final_key=proof['after_helpers_key']
    for k in [before_key,partition_key]:
        arrays[k]=prior[k].copy();assert ah(arrays[k])==proof['array_sha256'][k]
    assert np.array_equal(total(prior,oldcoeff),arrays[partition_key])
    scale_key='right_ring_post_partition_activation_scale';activation_key='right_ring_total_after_activation'
    arrays[scale_key]=activation['activation_scale'].copy();scale=arrays[scale_key]
    assert scale.dtype==np.float64 and scale.shape==(len(model.pos),)and np.isfinite(scale).all()and scale.min()>=0 and scale.max()<=1
    assert np.array_equal(scale[~mask],np.ones((~mask).sum()))
    arrays[activation_key]=total(activation,actcoeff);arrays[final_key]=total(arrays,newcoeff)
    expected_scaled=arrays[partition_key]*scale
    column_residuals={}
    for name in chain:
        old_id=prior['joint_names'].tolist().index(name);act_id=activation['joint_names'].tolist().index(name)
        old_column=np.where(prior['joints']==old_id,prior['weights'].astype(np.float64),0).sum(1)
        act_column=np.where(activation['joints']==act_id,activation['weights'].astype(np.float64),0).sum(1)
        column_residuals[name]=float(np.abs(act_column-old_column*scale).max())
    assert max(column_residuals.values())<1e-7
    residuals={'maximum_partition_rounding_residual':float(np.abs(arrays[before_key]-arrays[partition_key]).max()),
               'maximum_activation_rounding_residual':float(np.abs(arrays[activation_key]-expected_scaled).max()),
               'maximum_helper_rounding_residual':float(np.abs(arrays[final_key]-arrays[activation_key]).max()),
               'maximum_scaled_final_residual':float(np.abs(arrays[final_key]-expected_scaled).max())}
    assert all(v<1e-7 for v in residuals.values())
    keys=[before_key,partition_key,scale_key,activation_key,final_key]
    proof.update(post_partition_scale_key=scale_key,after_activation_key=activation_key,array_sha256={k:ah(arrays[k])for k in keys},**residuals)
    proof['dtype']='float64 proof arrays; totals derived from actual packed float32 weights; scale copied exactly from source float64 activation_scale'
    proof['expected_final_mass']='after_partition * post_partition_scale'
    proof['stage_order']=['original Ring partition','PIP redistribution preserving Ring mass','declared proximal activation scale','MCP helper redistribution preserving latent Ring mass']
    profile['chain_mass_joint_names']=list(positive);profile['chain_mass_joint_coefficients']=positive
    profile['coefficient_rule']='Seed chain_joints at1 and all other original joints at0. Recursively derive every helper coefficient as(1-fraction)*coefficient(first)+fraction*coefficient(last); do not infer by helper name.'
    profile['integration_rule']='The Ring1/2/3 profile was applied before PIP/MCP support. Do not reapply it. The declared later activation scales latent Ring total; fractional helpers preserve that scaled total within recorded float32 rounding.'
    profile['post_partition_activation']={'kind':'declared_continuous_proximal_activation','proposal':desc(ACT/'diagnostic_weights.npz'),'source_scale_key':'activation_scale','source_scale_array_sha256':ah(activation['activation_scale']),
        'weights':desc(ACT/'diagnostic_weights.npz'),'scale_array_key':'activation_scale','source_hand_weights':desc(PIP/'hand_weights_overlay.npz'),'source_hand_contract':desc(PIP/'helper_contract.json'),
        'input_weights':desc(PIP/'hand_weights_overlay.npz'),'input_contract':desc(PIP/'helper_contract.json'),'code':desc(actcode),'construction':desc(ACT/'construction.json'),'report':desc(ACT/'report.json'),'parameters':activation_report['construction'],
        'actual_pre_mcp_weights':desc(ACT/'diagnostic_weights.npz'),'actual_pre_mcp_total_key':activation_key,'maximum_per_column_scaling_roundoff':column_residuals,'meaning':'This is an authorized reduction of proximal non-thumb finger transport, returned to Hand; it is not claimed to preserve the unscaled Ring total.'}
    weights=out/'hand_weights_overlay.npz';np.savez_compressed(weights,**arrays)
    readback=read_arrays(weights)
    exact={k:bool(v.dtype==readback[k].dtype and v.shape==readback[k].shape and v.tobytes()==readback[k].tobytes())for k,v in frozen.items()};assert all(exact.values())
    contract.update(status='FROZEN_INTEGRATABLE_NAMED_HAND_INPUT_PENDING_FULL_MOTION_AND_EXPORT_REVIEW',weightsSha256=sha(weights),added_joints=copy.deepcopy(helpers['added_joints']),transforms=copy.deepcopy(helpers['transforms']),right_ring_profile=profile,
        qualityScope='Limited independent endpoint reviews retain CMC/DIP/PIP/MCP components for combined and full-motion retest. Complete HandRanges/FingerProbe, final export, and whole-character approval remain open.',
        mcpReviewedInput={'weights':desc(MCP/'diagnostic_weights.npz'),'helpers':desc(MCP/'diagnostic_helpers.json'),'code':desc(mcpcode),'construction':desc(MCP/'construction.json'),'report':desc(MCP/'report.json'),'independent_component_checkpoint':desc(review)},
        exactReviewedArraySha256={k:ah(v)for k,v in frozen.items()},maximumInfluences=int((arrays['weights']>0).sum(1).max()),
        handScope={'maskKey':'accessor_row_mask','selectedRowsKey':'selected_rows','selectedPositionsKey':'selected_positions','rows':int(mask.sum()),'sourceAccessorRows':len(model.pos),'rule':'Only selected accessor rows may replace a newer body skin. Source selected positions must match exactly.'})
    # Preserve historical construction metrics as provenance, not current claims.
    for k in ['changedRowsComparedWithCmc5','outsideChangedRowsPackedExact','pipVolumeMetrics']:
        if k in contract:contract.setdefault('priorComponentConstruction',{})[k]=contract.pop(k)
    contract['authoredRestAnchorProof']=anchor_proof
    write(out/'helper_contract.json',contract);write(out/'added-joints.json',helpers['added_joints']);write(out/'helpers.json',helpers['transforms'])
    assert hashes=={str(p.relative_to(ROOT)):sha(p)for p in paths}
    report={'status':'FROZEN_BYTES_PRESERVED_INTEGRATION_INPUT_NOT_CHARACTER_APPROVAL','codeSha256':sha(__file__),'inputs':hashes,'outputs':{p.name:sha(p)for p in [weights,out/'helper_contract.json',out/'added-joints.json',out/'helpers.json']},
        'originalDiagnosticArraysByteExact':exact,'ringCoefficients':positive,'ringResiduals':residuals,'ringProofArraySha256':proof['array_sha256'],'proofArraysCopiedFromSourceExact':{before_key:arrays[before_key].tobytes()==prior[before_key].tobytes(),partition_key:arrays[partition_key].tobytes()==prior[partition_key].tobytes(),scale_key:arrays[scale_key].tobytes()==activation['activation_scale'].tobytes()},
        'activationColumnScaleResiduals':column_residuals,'jointCount':len(names),'addedJointCount':len(helpers['added_joints']),'transformRuleCount':len(helpers['transforms']),'handRows':int(mask.sum()),'authoredRestAnchorProof':anchor_proof,'sourceInputsUnchanged':True,'sourceGeometryAndAllExistingJointMotionUnchanged':True,'noWholeHandOrCharacterApproval':True}
    write(out/'report.json',report);print(json.dumps({'folder':str(out.relative_to(ROOT)),'outputs':report['outputs'],'ringResiduals':residuals,'jointCount':len(names)},indent=2),flush=True)


if __name__=='__main__':main()
