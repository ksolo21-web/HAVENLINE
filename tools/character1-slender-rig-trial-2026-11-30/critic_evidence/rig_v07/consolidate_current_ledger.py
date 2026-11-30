"""Freeze the reviewed v07 scope; never edits a model or builder evidence."""
from pathlib import Path
from collections import Counter
import hashlib,json,sys
import numpy as np

ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'critic_evidence/rig_v07'
sys.path.insert(0,str(ROOT/'pipeline_tools/deps'))
from render_glb import GLB
def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()
candidate=ROOT/'local_rig/character1-slender-rig-v07.glb'
candidate_hash='7b3f2a76b1a203133c0ef8a2d7bc978851c294c363c5781c4f6b5a6a3c72a61f'
assert sha(candidate)==candidate_hash
g=GLB(candidate)
names=[g.j['nodes'][n]['name'] for n in g.skin['joints']]
ref=np.unique(g.faces)
old=json.loads((ROOT/'critic_evidence/rig_v06/whole-rig-ledger.json').read_text())
parts=old['parts']
for side in ('L','R'):
    for digit in ('Index','Middle','Ring','Little','Thumb'):
        part=next(p for p in parts if p['id']==digit.lower()+'.'+side)
        part['joints']=[n for n in names if n.startswith(digit) and n.endswith('.'+side)]
    for slot in ('index_middle','middle_ring','ring_little'):
        parts.append({'id':'slot_'+slot+'.'+side,'joints':[],
          'surface_scope':'Authored inner walls and the cut boundary between the named neighboring fingers; shares the rejected cap appearance.'})
assert len(parts)==66
assert set(n for p in parts for n in p['joints'])==set(names)
assert len(names)==120

# Independently localize every distinct retained hand pair from the complete scan.
context_path=ROOT/'evidence/rig_v07/dense_hand_finite_context/report.json'
context=json.loads(context_path.read_text())
events=context['strongest_per_clip_pair']
assert len(events)==372 and context['snapshot_receipt_count']==4239
assert all(e['both_faces_touch_hand_mask'] for e in events)
same_side=[]
for e in events:
    a,b=e['pair'];pa=g.pos[g.faces[a]];pb=g.pos[g.faces[b]]
    same_side.append(bool(np.all(pa[:,0]>0) and np.all(pb[:,0]>0) or np.all(pa[:,0]<0) and np.all(pb[:,0]<0)))
assert all(same_side)
used_faces=np.unique([f for e in events for f in e['pair']])
used_points=g.pos[g.faces[used_faces]].reshape(-1,3)

# Strict serialized constancy/influence proof for the diagnostic clips.
clip_motion={}
for animation in g.j['animations']:
    if animation['name'] not in ('FingerProbe','HandRanges'):continue
    active=set();channels=[]
    for ch in animation['channels']:
        sampler=animation['samplers'][ch['sampler']]
        arr=g.acc(sampler['output']);times=g.acc(sampler['input']).reshape(-1)
        delta=np.max(np.abs(arr-arr[0]),axis=1)
        changed=np.flatnonzero(delta!=0)
        if not len(changed):continue
        node=ch['target']['node'];active.add(node)
        channels.append({'node':g.j['nodes'][node]['name'],'path':ch['target']['path'],
           'maximum_stored_component_change':float(delta.max()),
           'first_nonconstant_key_s':float(times[changed[0]]),'last_nonconstant_key_s':float(times[changed[-1]])})
    inherited=set(active);todo=list(active)
    while todo:
        node=todo.pop()
        for child in g.j['nodes'][node].get('children',[]):
            if child not in inherited:inherited.add(child);todo.append(child)
    moving_joints=np.array([node in inherited for node in g.skin['joints']])
    moving_rows=np.any(moving_joints[g.joints] & (g.weights>0),axis=1)
    clip_motion[animation['name']]={'nonconstant_channels':channels,
       'referenced_rows_with_no_animated_ancestor_influence':int(np.sum(~moving_rows[ref])),
       'referenced_rows_with_animated_ancestor_influence':int(np.sum(moving_rows[ref])),
       'meaning':'Every omitted local channel is byte-constant across all stored keys. Unaffected positive-weight joint ancestry is therefore constant throughout interpolation; this is not a claim that all hand-clip surfaces are static.'}
proof={'candidate_sha256':candidate_hash,'all_120_joint_names_mapped':True,
       'hand_contact_context_sha256':sha(context_path),'complete_scan_poses':4239,'retained_hand_event_occurrences':33431,
       'unique_clip_pairs':len(events),'all_pair_faces_touch_actual_hand_overlay':True,'all_pairs_within_same_anatomical_hand':True,
       'minimum_absolute_source_X_on_event_faces_m':float(np.min(np.abs(used_points[:,0]))),
       'event_face_source_bounds_m':[used_points.min(0).tolist(),used_points.max(0).tolist()],
       'consequence':'The retained hand-event union contains no hand-versus-torso/leg/opposite-hand pair at the sampled poses. It does contain local same-hand folds; their finite and rendered dispositions remain necessary.',
       'hand_clip_serialized_motion':clip_motion,
       'limits':'This is a scope/constancy proof using the completed scan union, not an independent rerun of its triangle core, continuous-time clearance or native appearance approval.',
       'script_sha256':sha(__file__)}
(OUT/'independent-review-scope-proof.json').write_text(json.dumps(proof,indent=2)+'\n')

body_clips=['Walk','WalkForward','Run','RunForward','DeepKneeProbe']
clips=body_clips+['FingerProbe','HandRanges']
digits={d.lower()+'.'+s for d in ('Index','Middle','Ring','Little','Thumb') for s in ('L','R')}
fingers={d.lower()+'.'+s for d in ('Index','Middle','Ring','Little') for s in ('L','R')}
palms={'glove_palm.L','glove_palm.R'}
slots={p['id'] for p in parts if p['id'].startswith('slot_')}
hands=digits|palms|slots
arm_parts={p['id'] for p in parts if p['id'].split('.')[0] in ('clavicle','upper_arm','elbow','forearm','wrist','shoulder_panel','sleeve','wrist_cuff')}
body_evidence=['critic_evidence/rig_v06/Independent-V06-Body-Review.md','critic_evidence/rig_v07/body-evidence-transfer-verification.json','evidence/rig_v07/body-v06-equivalence.json','evidence/rig_v07/dense_full_scan/summary.json']
hand_evidence=['critic_evidence/rig_v07/Independent-V07-Hand-Visual-Findings.md','critic_evidence/rig_v07/hand-cycle-review-progress.json','critic_evidence/rig_v07/current_hand_contact_context/Independent-Witness-Disposition.json','critic_evidence/rig_v07/dense_hand_strain_context/Independent-Strain-and-PIP-Disposition.json','evidence/rig_v07/dense_hand_finite_context/report.json','evidence/rig_v07/dense_hand_finite_context/precision-addendum.json','critic_evidence/rig_v07/independent-review-scope-proof.json']
forearm_evidence=['critic_evidence/rig_v07/Independent-V07-Forearm-Wrist-Supplement.md','critic_evidence/rig_v07/forearm_wrist_sequence/manifest.json','critic_evidence/rig_v07/independent-review-scope-proof.json']
appearance_evidence=['critic_evidence/rig_v07/Independent-V07-Hand-Visual-Findings.md','critic_evidence/rig_v07/cap-uv-v02-native-appearance-review.json','critic_evidence/rig_v07/cap-normal-v02-native-appearance-review.json']
checks=[]
for part in parts:
    pid=part['id']
    for clip in clips:
        for check in ('transforms','deformation','clearance','temporal_continuity'):
            if check=='deformation' and (pid in slots or pid in fingers and clip not in body_clips):
                status='FAIL_VISIBLE_CAP_APPEARANCE'
                finding='The shared cut-side wall has a conspicuous flat ledge/ribbon in exposed curl use states. A resting body-clip repetition of this failure records shared rejected surface scope, not a newly observed failure in each separate body pose. Finger articulation/clearance observations do not override this appearance failure.'
                evidence=appearance_evidence
            elif clip in body_clips and pid not in hands:
                status='PASS_BOUNDED_EXACT_BODY_TRANSFER'
                finding='The reviewed v06 body-only surface, named skin, inverse binds and relevant animation are exact on v07 under the documented excluded-hand scope. The fresh whole-v07 scan and hand-event localization contain no added hand-versus-body event. Retained cloth/boot folds and material contact movement stay explicitly qualified.'
                evidence=body_evidence+['critic_evidence/rig_v07/independent-review-scope-proof.json']
            elif clip in body_clips:
                status='PASS_FIXED_BODY_CLIP_HAND_PHYSICS'
                finding='Serialized hand/helper transforms are constant relative to the forearm during these body clips. Actual forearm-local surface checks and the fresh all-clip scan retain only local same-hand contacts; no torso/leg/opposite-hand pair occurs. This does not approve the shared cap appearance.'
                evidence=hand_evidence+['critic_evidence/rig_v07/body-clip-hand-shape-constancy.json']
            elif pid in hands:
                status='PASS_BOUNDED_HAND_PHYSICAL_CHECK'
                finding='Actual full chronological exported cycles, both-hand multiview peaks, source-relative contact/strain macros and complete sampled triangle context support this physical check. Small local creases remain documented. The cap appearance failure remains separate and blocks the release; no external prop attachment or Little pad-touch claim.'
                evidence=hand_evidence
                if pid.startswith('thumb'):evidence=evidence+['evidence/rig_v07/exported_functional_contract/report.json']
            elif clip=='HandRanges' and pid in arm_parts:
                status='PASS_BOUNDED_FOREARM_WRIST_SUPPLEMENT'
                finding='All four per-side arm view sequences cover the actual forearm/wrist entry, rotation and return. Six-angle whole-body context and serialized motion scope supplement the hand cameras. No visible cuff detachment, new elbow collapse or temporal pop was found.'
                evidence=forearm_evidence+['evidence/rig_v07/dense_full_scan/summary.json']
            else:
                status='PASS_STATIC_DIAGNOSTIC_BODY_SCOPE'
                finding='This body region has no active local/ancestor deformation in the supplied diagnostic range, per serialized channel/influence scope. Static source/current body context and the complete all-surface diagnostic scan remain the evidence; no new animated range is claimed for this region.'
                evidence=['critic_evidence/rig_v07/independent-review-scope-proof.json','critic_evidence/Source-Preflight-Independent-Review.md','critic_evidence/rig_v07/forearm_wrist_sequence/manifest.json','evidence/rig_v07/dense_full_scan/summary.json']
            checks.append({'part':pid,'clip':clip,'check':check,'status':status,'finding':finding,'evidence':evidence})
assert len(checks)==66*7*4==1848
counts=Counter(c['status'] for c in checks)
globals_=[
 {'id':'source_identity_and_bounded_preservation','status':'PASS','evidence':['evidence/rig_v07/img2_export_parity/comparison.json','evidence/rig_v07/export-mechanics.json']},
 {'id':'all_120_joints_inventory','status':'PASS','evidence':['evidence/rig_v07/dense_full_scan/structure.json','critic_evidence/rig_v07/independent-review-scope-proof.json']},
 {'id':'five_body_clips_motion_and_deep_knee','status':'PASS_BOUNDED_9_5_WITH_EXACT_TRANSFER','evidence':body_evidence},
 {'id':'foot_roll_contact_and_loops','status':'PASS_WITH_RECORDED_NONZERO_MATERIAL_DISPLACEMENT','evidence':['critic_evidence/rig_v06/independent_motion/independent-motion-contact-and-loops.json','critic_evidence/rig_v06/walk_rollover_fixed_world/manifest.json','evidence/rig_v07/body-v06-equivalence.json']},
 {'id':'hand_full_cycle_physical_behavior','status':'REVIEWED_CAP_APPEARANCE_STILL_FAILED','evidence':hand_evidence},
 {'id':'functional_index_and_fist_contact_states','status':'PASS_BOUNDED_EXPORTED_CONTRACT_AND_VIEWS','evidence':['evidence/rig_v07/exported_functional_contract/report.json','critic_evidence/rig_v07/Independent-V07-Hand-Visual-Findings.md']},
 {'id':'complete_sampled_collision_coverage','status':'PASS_COVERAGE_WITH_CLASSIFIED_RETAINED_CONTACTS_NOT_ZERO_INTERSECTIONS','evidence':['evidence/rig_v07/dense_full_scan/summary.json','evidence/rig_v07/dense_hand_finite_context/report.json','evidence/rig_v07/dense_hand_finite_context/precision-addendum.json']},
 {'id':'four_grounded_declared_transitions','status':'PASS_BOUNDED_9_5','evidence':['critic_evidence/rig_v07/declared-transition-review.json']},
 {'id':'raw_declared_transitions','status':'FAIL_FLOOR_CONTACT_DIAGNOSTIC_NOT_APPROVED','evidence':['critic_evidence/rig_v07/declared-transition-review.json']},
 {'id':'cap_appearance','status':'FAIL','evidence':appearance_evidence},
 {'id':'final_native_pbr_and_reimport_review','status':'INCOMPLETE_CURRENT_V07_NATIVE_BATCH_AND_NO_APPROVED_REPAIR_EXPORT','evidence':['evidence/rig_v07/native_pbr/RUN-ERROR.json','evidence/rig_v07/native_pbr/views/manifest.json']},
 {'id':'whole_character_release','status':'NOT_APPROVED','evidence':[]},
 {'id':'active_game_integration','status':'OUT_OF_SCOPE_NOT_PERFORMED','evidence':[]},
]
all_evidence=sorted({e for c in checks+globals_ for e in c['evidence']})
for e in all_evidence:assert (ROOT/e).is_file(),e
ledger={'schema':'havenline-independent-whole-character-blocked-ledger-v2','candidate':{'path':str(candidate.relative_to(ROOT)),'sha256':candidate_hash},
 'independent_critic':'/root/rig_critic','status':'REJECTED_CURRENT_CAP_APPEARANCE_FINAL_EXPORT_GATE_INCOMPLETE','release_approved':False,
 'whole_character_score':7.0,'score_meaning':'Current incomplete/failed candidate assessment, not an average of component passes. Visible cap ledges and incomplete final native review block release.',
 'threshold':{'strictly_greater_than':9.0,'motion_minimum':9.5,'target':10,'all_mandatory_checks_required':True},
 'bounded_component_scores':{'five_body_clips_with_exact_v06_transfer':9.5,'forearm_wrist_supplement':9.5,'four_declared_grounded_transitions':9.5},
 'parts':parts,'all_skin_joints':names,'clips':clips,'checks':checks,'check_counts':dict(counts),'part_clip_check_total':len(checks),
 'global_checks':globals_,'evidence_sha256':{e:sha(ROOT/e) for e in all_evidence},
 'inspection_method':'Actual complete chronological frame sequences, meaningful angles and focused exact-pose contexts; no claim of literal real-time MP4 playback.',
 'limits':['No hosted Meshy auto-rig success or Mixamo compatibility claim','No active game replacement or engine integration','No arbitrary-transition or continuous-time clearance guarantee','Original layered mesh retains classified contacts; segment lengths are not penetration depths','The pending geometry repair must reopen affected surface, appearance, native/export and interaction checks on its exact bytes'],
 'next_action':'Review one bounded true edge-fillet diagnostic. If selected, independently prove retained-surface equivalence, scan changed descendants versus the whole mesh across all4239 clip poses and156 transition poses, and inspect fresh full hand cycles/native PBR before a final candidate score.',
 'script_sha256':sha(__file__)}
(OUT/'whole-rig-ledger.json').write_text(json.dumps(ledger,indent=2)+'\n')
print(json.dumps({'parts':66,'joints':120,'checks':1848,'counts':dict(counts),'release_approved':False,'ledger_sha256':sha(OUT/'whole-rig-ledger.json'),'scope_proof_sha256':sha(OUT/'independent-review-scope-proof.json')}),flush=True)
