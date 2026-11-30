#!/usr/bin/env python3
"""Exercise Ring-profile integration policy on frozen real source-row skins.

The additional Ring midpoint is an explicitly synthetic mechanical fixture,
not a selected skin or a deformation improvement. No GLB is exported.
"""
from pathlib import Path
import copy,hashlib,json,sys
import numpy as np

ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'local_rig'))
import build_combined_candidate as B

OUT=ROOT/'evidence/combined_builder_ring_contract/v01'
HAND=ROOT/'evidence/rig_v05/functional_thumb_opposition/integration_hand_base_v02'
EXPECTED_WEIGHTS='cbb7532c04ae16c0c39506050a42afaa4472bdfb0b67a932c75245c83f1a286c'
EXPECTED_CONTRACT='80f7991b6242c3c66ed43ac3b7eaeff7bf2ae6cd1860724083a73fabe475d887'
LANDMARKS=ROOT/'evidence/anatomy_fit/hand-landmarks-and-webs.json'

def descriptor(p):return {'path':str(Path(p).relative_to(ROOT)),'sha256':B.sha(p)}
def actual_arrays(path):
    with np.load(path,allow_pickle=False)as z:return {k:v.copy()for k,v in z.items()}

def main():
    OUT.mkdir(parents=True,exist_ok=True)
    input_paths=[HAND/'hand_weights_overlay.npz',HAND/'helper_contract.json',LANDMARKS,
        ROOT/'local_rig/character1-slender-rig-v05.glb',ROOT/'local_rig/repaired_rig_v03_correctives/rig.json']
    hashes={str(p.relative_to(ROOT)):B.sha(p)for p in input_paths}
    assert B.sha(input_paths[0])==EXPECTED_WEIGHTS and B.sha(input_paths[1])==EXPECTED_CONTRACT
    model=B.GLB(input_paths[3]);source=actual_arrays(input_paths[0]);contract=B.load_json(input_paths[1])
    names=list(map(str,source['joint_names']));allowed=B.hand_domain(ROOT/'evidence/hand_weights/v02c/ownership.npz',model)
    hand={'weights':descriptor(input_paths[0]),'helper_contract':descriptor(input_paths[1]),'_loaded_contract':contract}
    selection={'mode':'already_applied_by_hand_overlay','landmarks':descriptor(LANDMARKS)}
    results=[]
    def check(name,config,j,w,labels,spec,rules,expected_error=None):
        before_j=j.copy();before_w=w.copy();inputs=B.Inputs()
        try:oj,ow,report=B.ring_policy(config,j,w,labels,model.pos,allowed,spec,rules,inputs)
        except ValueError as error:
            if expected_error is None or expected_error not in str(error):raise
            results.append({'case':name,'passed':True,'expected_rejection':str(error)})
            assert np.array_equal(j,before_j)and np.array_equal(w,before_w)
            return
        if expected_error:raise AssertionError('Expected rejection did not occur: '+name)
        inputs.unchanged()
        if report['mode']!='apply_040_024':
            assert np.array_equal(oj,before_j)and np.array_equal(ow,before_w)
        results.append({'case':name,'passed':True,'report':report})
        return oj,ow,report
    j,w=source['joints'],source['weights']
    check('real83joint_preapplied_overlay_retained',{'right_ring_partition':selection},j,w,names,hand,contract['transforms'])
    check('old_apply_rejected_on_explicit_preapplied_claim',{'right_ring_partition':{'landmarks':descriptor(LANDMARKS)}},j,w,names,hand,contract['transforms'],'double application prohibited')
    check('missing_policy_is_not_a_silent_disable',{},j,w,names,hand,contract['transforms'],'explicit right_ring_partition policy')
    check('explicit_disable_retains_all_actual_packed_entries',{'right_ring_partition':{'mode':'disabled','reason':'Mechanical control: preserve already provided skin, no Ring verification claimed.'}},j,w,names,hand,contract['transforms'])
    check('explicit_null_is_supported_disable',{'right_ring_partition':None},j,w,names,hand,contract['transforms'])
    # An actual source-row redistribution from Ring1/2 into a named half-angle
    # support exercises the failure that the old post-overlay pass would cause.
    fixture=OUT/'synthetic_ring_helper';fixture.mkdir(exist_ok=True)
    helper='FixtureRingPIPMid.R';fnames=names+[helper];ids={n:i for i,n in enumerate(fnames)}
    old=B.dense(j,w,len(fnames));new=old.copy();a,b=ids['Ring1.R'],ids['Ring2.R'];h=ids[helper]
    shared=2*np.minimum(old[:,a],old[:,b]);new[:,a]=old[:,a]-shared/2;new[:,b]=old[:,b]-shared/2;new[:,h]=shared
    changed=shared>0;assert np.any(changed)and not np.any(changed&~allowed)
    assert np.max((new>0).sum(1))<=4
    fj=j.copy();fw=w.copy();top=np.argsort(new,axis=1)[:,-4:][:,::-1]
    fj[changed]=top[changed];fw[changed]=np.take_along_axis(new,top,axis=1)[changed].astype(np.float32)
    B.validate_skin(fj,fw,len(fnames),len(model.pos))
    actual=B.dense(fj,fw,len(fnames));arrays={k:v.copy()for k,v in source.items()}
    arrays.update(joints=fj,weights=fw,joint_names=np.array(fnames),selected_joints=fj[source['selected_rows']],selected_weights=fw[source['selected_rows']])
    group=contract['right_ring_profile']['chain_mass_joint_names']+[helper]
    arrays['right_ring_total_after_helpers']=actual[:,[ids[n]for n in group]].sum(1)
    path=fixture/'hand_weights_overlay.npz';assert not path.exists();np.savez_compressed(path,**arrays)
    fc=copy.deepcopy(contract);source_rig=B.load_json(input_paths[-1]);anchor=next(x for x in source_rig['joints']if x['name']=='Ring2.R')
    fc['status']='SYNTHETIC_MECHANICAL_FIXTURE_NOT_SELECTED_NOT_QUALITY_APPROVED'
    fc['added_joints'].append({'name':helper,'parent':'Ring2.R','rest_translation':anchor['rest_translation'],'rest_rotation':anchor['rest_rotation'],'rest_scale':anchor['rest_scale']})
    fc['transforms'].append({'target':helper,'first':'Ring1.R','last':'Ring2.R','anchor':'Ring2.R','fraction':.5})
    fc['weightsSha256']=B.sha(path);fc['right_ring_profile']['chain_mass_joint_names']=group
    key='right_ring_total_after_helpers';fc['right_ring_profile']['chain_total_proof']['array_sha256'][key]=B.array_sha(arrays[key])
    B.write(fixture/'helper_contract.json',fc)
    fs={'weights':descriptor(path),'helper_contract':descriptor(fixture/'helper_contract.json'),'_loaded_contract':fc}
    check('live_ring_helper_mass_preserved_without_repartition',{'right_ring_partition':selection},fj,fw,fnames,fs,fc['transforms'])
    check('post_helper_apply_rejected_with_valid_profile_claim',{'right_ring_partition':{'mode':'apply_040_024','landmarks':descriptor(LANDMARKS)}},fj,fw,fnames,fs,fc['transforms'],'double application prohibited')
    no_claim=copy.deepcopy(fs);no_claim['_loaded_contract'].pop('right_ring_profile');no_claim['_loaded_contract'].pop('right_ring_partition',None)
    check('live_helper_guard_does_not_trust_claim_metadata',{'right_ring_partition':{'mode':'apply_040_024','landmarks':descriptor(LANDMARKS)}},fj,fw,fnames,no_claim,fc['transforms'],'live Ring-derived helper mass')
    omitted=copy.deepcopy(fs);omitted['_loaded_contract']['right_ring_profile']['chain_mass_joint_names'].remove(helper)
    check('undeclared_live_ring_helper_rejected',{'right_ring_partition':selection},fj,fw,fnames,omitted,fc['transforms'],'omitted from')
    bad_hash=copy.deepcopy(fs);bad_hash['_loaded_contract']['right_ring_profile']['chain_total_proof']['array_sha256'][key]='0'*64
    check('tampered_mass_array_fingerprint_rejected',{'right_ring_partition':selection},fj,fw,fnames,bad_hash,fc['transforms'],'fingerprint mismatch')
    bad_landmarks=copy.deepcopy(fs);bad_landmarks['_loaded_contract']['right_ring_profile']['landmarks_sha256']='0'*64
    check('wrong_source_landmark_provenance_rejected',{'right_ring_partition':selection},fj,fw,fnames,bad_landmarks,fc['transforms'],'landmark fingerprint mismatch')
    # Even a coherently rehashed proof must match the actual packed skin.
    forged={k:v.copy()for k,v in arrays.items()};row=int(np.flatnonzero(changed)[0]);forged[key][row]+=.001
    forged_path=fixture/'bad_proof_only.npz';np.savez_compressed(forged_path,**forged)
    forged_spec=copy.deepcopy(fs);forged_spec['weights']=descriptor(forged_path)
    forged_spec['_loaded_contract']['right_ring_profile']['chain_total_proof']['array_sha256'][key]=B.array_sha(forged[key])
    check('rehashed_false_packed_mass_proof_rejected',{'right_ring_partition':selection},fj,fw,fnames,forged_spec,fc['transforms'],'does not match actual overlaid packed weights')
    # Preserve legacy application on a real unprofiled, pre-Ring-helper input.
    legacy_path=ROOT/'evidence/rig_v05/functional_thumb_opposition/sampled_cmc/samples_5/hand_weights_overlay.npz'
    legacy_contract=ROOT/'evidence/rig_v05/functional_thumb_opposition/sampled_cmc/samples_5/helper_contract.json'
    legacy=actual_arrays(legacy_path);ln=list(map(str,legacy['joint_names']));lc=B.load_json(legacy_contract)
    ls={'weights':descriptor(legacy_path),'helper_contract':descriptor(legacy_contract),'_loaded_contract':lc}
    got=check('legacy_pre_helper_apply_matches_original_formula',{'right_ring_partition':{'mode':'apply_040_024','landmarks':descriptor(LANDMARKS)}},legacy['joints'],legacy['weights'],ln,ls,lc['transforms'])
    expected=B.apply_ring_partition(legacy['joints'],legacy['weights'],ln,model.pos,allowed,B.load_json(LANDMARKS))
    assert np.array_equal(got[0],expected[0])and np.array_equal(got[1],expected[1])
    # Quantify why the prohibited old action is not an innocuous duplicate.
    chain=B.load_json(LANDMARKS)['hands']['R']['digits']['ring']['joints'];pip=-chain['PIP']['position'][0];dip=-chain['DIP']['position'][0]
    x=-model.pos[:,0].astype(float);pa=np.clip((x-pip+.020)/.040,0,1);pb=np.clip((x-dip+.012)/.024,0,1)
    cols=[ids[n]for n in ['Ring1.R','Ring2.R','Ring3.R']];unsafe=actual.copy();unsafe[:,cols]=actual[:,cols].sum(1)[:,None]*np.stack([1-pa,pa-pb,pb],1)
    delta=np.abs(unsafe-actual);worst=np.unravel_index(np.argmax(delta),delta.shape)
    consequence={'hypothetical_unprotected_post_helper_repartition_only':True,
        'rows_that_would_change':int(np.any(delta>1e-12,axis=1).sum()),'maximum_joint_fraction_change':float(delta.max()),
        'worst_source_row':int(worst[0]),'worst_joint':fnames[worst[1]],
        'rows_that_would_require_more_than_four_influences':int(((unsafe>0).sum(1)>4).sum()),
        'actual_fixture_rows_with_helper_mass':int(changed.sum()),'fixture_maximum_helper_mass':float(shared.max()),
        'note':'This hypothetical unsafe field was not selected, exported or written over any skin.'}
    real_manifest=B.load_json(OUT/'preapplied-real-inputs.json');synthetic_manifest=copy.deepcopy(real_manifest)
    synthetic_manifest['hand_overlay']={'weights':descriptor(path),'helper_contract':descriptor(fixture/'helper_contract.json'),'mask_key':'accessor_row_mask'}
    synthetic_manifest['pending']='Synthetic Ring-helper mechanics fixture only; no deformation approval and no GLB export.'
    B.write(OUT/'synthetic-helper-inputs.json',synthetic_manifest)
    assert hashes=={str(p.relative_to(ROOT)):B.sha(p)for p in input_paths}
    report={'status':'BUILDER_RING_POLICY_FIXTURE_CHECKS_PASS_NOT_RIG_APPROVAL','code_sha256':B.sha(ROOT/'local_rig/build_combined_candidate.py'),
        'fixture_script_sha256':B.sha(__file__),'checks':results,'all_checks_pass':all(x['passed']for x in results),'check_count':len(results),
        'input_sha256':hashes,'selected_inputs_unchanged':True,'no_glb_export':True,
        'unsafe_old_action_diagnosis':consequence,'synthetic_fixture_weights_sha256':B.sha(path),'synthetic_fixture_contract_sha256':B.sha(fixture/'helper_contract.json')}
    B.write(OUT/'policy-fixture-report.json',report)
    print(json.dumps({k:v for k,v in report.items()if k not in ['checks','input_sha256']},indent=2))

if __name__=='__main__':main()
