#!/usr/bin/env python3
"""Replayable HandRanges keys for useful fist and Index/Little-side opposition.

Original timing and all non-hand channels are copied from frozen v05. Four
finger full-closure tracks remain byte-exact; only its thumb posture changes.
Old impossible opposition paths are replaced by the surface-screened staged
poses. FingerProbe, partial curl, spread and wrist ranges remain unchanged.
"""
import json
import numpy as np
from fit_thumb_motion import ROOT,Trial,sha,smooth
from test_functional_thumb_paths import endpoint,mix_quat,pose


def main():
    base=ROOT/'evidence/rig_v05/functional_thumb_opposition';out=base/'hand_ranges_keys_v01';out.mkdir(exist_ok=True)
    if(out/'report.json').exists():raise FileExistsError(out/'report.json')
    candidate=ROOT/'local_rig/character1-slender-rig-v05.glb';branch=ROOT/'evidence/rig_v05/thumb_branch_field_fit/branch_partition_weights.npz';semantics=ROOT/'local_rig/repaired_rig_v03_correctives/semantics.json'
    trial=Trial(candidate,branch,semantics);model=trial.model;mixer=trial.mixer
    nodes=model.skin['joints'];names=[model.j['nodes'][n]['name']for n in nodes];node_to_joint={n:i for i,n in enumerate(nodes)}
    animation=next(a for a in model.j['animations']if a['name']=='HandRanges');times=None
    for channel in animation['channels']:
        sampler=animation['samplers'][channel['sampler']];tt=model.acc(sampler['input']).reshape(-1)
        assert sampler.get('interpolation','LINEAR')=='LINEAR'
        if times is None:times=tt.copy()
        else:assert np.array_equal(times,tt)
    rest=mixer.sample_local('HandRanges',0.)
    translations=np.broadcast_to(rest[0][nodes],(len(times),len(nodes),3)).copy().astype(np.float32)
    rotations=np.broadcast_to(rest[1][nodes],(len(times),len(nodes),4)).copy().astype(np.float32)
    scales=np.broadcast_to(rest[2][nodes],(len(times),len(nodes),3)).copy().astype(np.float32)
    for channel in animation['channels']:
        sampler=animation['samplers'][channel['sampler']];values=model.acc(sampler['output']);i=node_to_joint[channel['target']['node']];kind=channel['target']['path']
        {'translation':translations,'rotation':rotations,'scale':scales}[kind][:,i]=values
    assert np.array_equal(scales,np.ones_like(scales)),'Key archive contract does not discard nonidentity scale tracks'
    original_t,original_q=translations.copy(),rotations.copy()
    goals={};endpoint_paths=[]
    for case in ['index','grip','little']:
        goals[case],paths=endpoint(trial,case);endpoint_paths+=paths
    thumbs=[names.index(f'Thumb{k}.{side}')for side in ['L','R']for k in [1,2,3]]
    handrot=[names.index(f'{d}{k}.{side}')for side in ['L','R']for d in ['Thumb','Index','Middle','Ring','Little']for k in [1,2,3]]
    fingers=sorted(set(handrot)-set(thumbs));body=sorted(set(range(len(names)))-set(handrot))
    stage=[]
    for i,t32 in enumerate(times):
        t=float(t32)
        # Honor named segment boundaries at their stored float32 key values.
        # This avoids creating spurious tiny rotations in preserved boundary
        # keys (for example float32(3.8) is slightly below decimal3.8).
        for boundary in [1.6,1.8,3.6,3.8,5.2,6.3,7.4]:
            if t32==np.float32(boundary):
                t=boundary
                break
        if 1.6<t<3.8:
            if t<1.8:amount=float(smooth((t-1.6)/.2));label='grip_thumb_prepare'
            elif t<=3.6:amount=1.;label='original_full_finger_closure_with_fitted_thumb'
            else:amount=float(smooth((3.8-t)/.2));label='grip_thumb_release'
            source_nodes=[nodes[j]for j in thumbs]
            rotations[i,thumbs]=mix_quat(rest[1][source_nodes],goals['grip'][1][source_nodes],amount).astype(np.float32)
            stage.append((i,label))
        elif 5.2<t<7.4:
            case='index' if t<=6.3 else 'little';start=5.2 if case=='index' else 6.3;end=6.3 if case=='index' else 7.4
            u=1-abs(2*(t-start)/(end-start)-1)
            tr,q,_,_,_,progress=pose(trial,rest,goals[case],u,.35)
            rotations[i,handrot]=q[[nodes[j]for j in handrot]].astype(np.float32)
            translations[i,handrot]=tr[[nodes[j]for j in handrot]].astype(np.float32)
            stage.append((i,case+'_opposition_'+('approach'if t<(start+end)/2 else'return')))
    assert np.array_equal(translations[:,body],original_t[:,body])and np.array_equal(rotations[:,body],original_q[:,body])
    assert np.array_equal(translations,original_t),'No source joint pivot/translation edits are intended'
    closure=(times>=1.8)&(times<=3.6)
    assert np.array_equal(rotations[closure][:,fingers],original_q[closure][:,fingers])
    preserved_windows=(times<=1.6)|((times>=3.8)&(times<=5.2))|(times>=7.4)
    assert np.array_equal(rotations[preserved_windows],original_q[preserved_windows])
    assert np.array_equal(rotations[0],rotations[-1])and np.array_equal(translations[0],translations[-1])
    archive=out/'motion-keys.npz';np.savez_compressed(archive,joint_names=np.array(names),HandRanges_times=times,
        HandRanges_rotations=rotations,HandRanges_translations=translations)
    changed=np.any(rotations!=original_q,axis=(0,2));inputfiles=[candidate,branch,semantics]+endpoint_paths
    report={'status':'REPLAYABLE_HANDRANGES_PROPOSAL_PENDING_FINAL_SKIN_AND_MOTION_REVIEW','codeSha256':sha(__file__),
        'inputSha256':{str(p.relative_to(ROOT)):sha(p)for p in inputfiles},'motionKeysSha256':sha(archive),
        'clip':'HandRanges','jointNames':names,'keyCount':len(times),'durationS':float(times[-1]),'maximumKeySpacingS':float(np.diff(times.astype(float)).max()),
        'changedRotationTrackNames':[names[i]for i in np.flatnonzero(changed)],'changedRotationKeyRows':int(np.any(rotations!=original_q,axis=(1,2)).sum()),
        'proofs':{'originalTimesByteExact':True,'allOriginalJointTranslationsByteExact':True,'allNonHandRotationsByteExact':True,
            'allFourFingerFullClosureRotationTracksByteExact':True,'partialCurlSpreadWristAndEndWindowsByteExact':True,'scaleTracksAllIdentity':True,
            'startAndEndLocalTrsIdentical':True,'separateFingerProbeNotChanged':True},
        'segments':[{'timeS':[1.6,1.8],'action':'Prepare thumb over open fist with smoothstep shortest-arc rotation.'},
            {'timeS':[1.8,3.6],'action':'Retain original four-finger full-closure key bytes and timing; hold fitted relaxed thumb.'},
            {'timeS':[3.6,3.8],'action':'Release thumb before unchanged spread diagnostic.'},
            {'timeS':[5.2,6.3],'action':'Index-pad opposition: thumb placed first for35percent of each approach; fingers close for65percent, return reverses the path.'},
            {'timeS':[6.3,7.4],'action':'Meaningful toward-Little opposition with explicit remaining pad gap; same staged approach and reverse return.'}],
        'integration':{'joint_name_mapping':'Original78 joints; appended CMC/DIP/PIP support tracks must be baked by the helper recipe layer after importing these keys.',
            'builder_key_archive':{'path':str(archive.relative_to(ROOT)),'sha256':sha(archive),'clips':[{'name':'HandRanges'}]},
            'preserve_clips_change':'Remove HandRanges from preserve_clips and add this explicit named replacement archive. Keep FingerProbe and other approved tracks according to the root manifest.'},
        'limitations':'Preliminary source-surface screen uses analytic helper transforms. Final combined GLB interpolation, dense collisions, temporal renders and independent whole-hand review remain required. No literal Little-pad touch is claimed.'}
    (out/'report.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps({k:report[k]for k in ['motionKeysSha256','keyCount','durationS','changedRotationTrackNames','proofs']}),flush=True)


if __name__=='__main__':main()
