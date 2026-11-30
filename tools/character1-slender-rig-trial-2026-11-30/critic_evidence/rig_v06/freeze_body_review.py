"""Freeze independent v06 body component disposition; no candidate mutation."""
from pathlib import Path
import copy,hashlib,json
HERE=Path(__file__).resolve().parent;ROOT=HERE.parents[1]
SHA='c7b0a9d3aeeb397cbc3ca3cc259523a9e762bde6a59491da4b75e71fcea910a8'
candidate=ROOT/'local_rig/character1-slender-body-trial-v06.glb'
assert hashlib.sha256(candidate.read_bytes()).hexdigest()==SHA
def read(p):return json.loads((ROOT/p).read_text())
def digest(p):return hashlib.sha256((ROOT/p).read_bytes()).hexdigest()
cycle=read('critic_evidence/rig_v06/cycle-manifest.json')
scan=read('evidence/rig_v06/dense_body_scan/summary.json')
structure=read('evidence/rig_v06/dense_body_scan/structure.json')
numeric=read('critic_evidence/rig_v06/independent_motion/independent-motion-contact-and-loops.json')
assert cycle['sha256']==SHA and scan['candidate_sha256']==SHA and numeric['candidate_sha256']==SHA
assert scan['completed_poses']==scan['required_poses']==1543
assert digest('critic_evidence/rig_v06/forward_auxiliary_review/Independent-Forward-Auxiliary-Review.md')=='01138ddc405d65d701f6df295af72bfde4dc41524b3e4cb8ac79b78c2e4b95ba'
parts=copy.deepcopy(read('critic_evidence/rig_v05/whole-rig-ledger.json')['parts'])
joint_names=[x['name']for x in structure['joint_weight_totals']]
for p in parts:
    if p['id'].startswith('elbow.'):p['joints'].append('ElbowMid.'+p['id'].split('.')[-1])
    if p['id'].startswith('thumb.'):
        side=p['id'].split('.')[-1];p['joints'] += ['ThumbCMC25.'+side,'ThumbCMC75.'+side]
    if p['id']=='index.L':p['joints']+=['IndexDIPMid.L','IndexPIPMid.L']
    if p['id']=='middle.L':p['joints']+=['MiddlePIPMid.L']
    if p['id']=='ring.L':p['joints']+=['RingPIPMid.L']
    if p['id']=='index.R':p['joints']+=['IndexPIPMid.R']
    if p['id']=='middle.R':p['joints']+=['MiddlePIPMid.R']
    p['joints']=[j for j in p['joints']if j in joint_names]
covered={j for p in parts for j in p['joints']}
assert set(joint_names)<=covered,(set(joint_names)-covered)
body_clips=['Walk','WalkForward','Run','RunForward','DeepKneeProbe'];clips=body_clips+['FingerProbe','HandRanges']
hand_prefixes=('glove_palm.','index.','middle.','ring.','little.','thumb.')
checks=[]
ev=['critic_evidence/rig_v06/cycle-manifest.json','evidence/rig_v06/dense_body_scan/summary.json','critic_evidence/rig_v06/independent_motion/independent-motion-contact-and-loops.json','critic_evidence/rig_v06/Independent-V06-Body-Review.md']
for part in parts:
    for clip in clips:
        for check in ['transforms','deformation','clearance','temporal_continuity']:
            ishand=part['id'].startswith(hand_prefixes)
            if clip not in body_clips:
                status='UNTESTED_IN_BODY_REVIEW';finding='Legacy diagnostic hand clips deliberately remain unapproved; final functional hand contract is a separate candidate.'
            elif ishand:
                status='DEFERRED_TO_FINAL_HAND_CANDIDATE';finding='Actual hands were present in full-character captures and whole-mesh scans, but isolated root/cap contacts and hand function are not approved by this body component review.'
            else:
                status='PASS_BOUNDED_BODY_COMPONENT';finding='Actual full-cycle visual coverage and exported surface/transform evidence support this supplied body clip. Retained local overlaps and strain are dispositioned in the report; this is not exact-zero collision or arbitrary-pose approval.'
            checks.append({'part':part['id'],'clip':clip,'check':check,'status':status,'finding':finding,'evidence':ev if clip in body_clips else []})
global_checks=[
 {'id':'source_and_repaired_geometry_identity','status':'PASS','evidence':['evidence/rig_v06/img2_export_parity/comparison.json','evidence/rig_v06/export-mechanics.json']},
 {'id':'all_90_joints_structural_inventory','status':'PASS','evidence':['evidence/rig_v06/dense_body_scan/structure.json']},
 {'id':'five_body_clips_full_cycle_views','status':'PASS','evidence':['critic_evidence/rig_v06/cycle-manifest.json','critic_evidence/rig_v06/forward_auxiliary_review/Independent-Forward-Auxiliary-Review.md']},
 {'id':'source_floor_and_actual_sole_roll','status':'PASS_WITH_RECORDED_MATERIAL_MOTION','evidence':['critic_evidence/rig_v06/independent_motion/independent-motion-contact-and-loops.json','critic_evidence/rig_v06/walk_rollover_fixed_world/manifest.json']},
 {'id':'sampled_full_surface_body_clearance_practical','status':'PASS_WITH_RECORDED_CLOTH_CONTACTS_HANDS_DEFERRED','evidence':['evidence/rig_v06/dense_body_scan/summary.json','critic_evidence/rig_v06/deep_knee_contact_context/independent-deep-knee-context.json','critic_evidence/rig_v06/deep_knee_right_contact_context/independent-deep-knee-context.json']},
 {'id':'loop_endpoint_and_velocity_context','status':'PASS','evidence':['critic_evidence/rig_v06/independent_motion/independent-motion-contact-and-loops.json']},
 {'id':'all_ten_finger_function_and_hand_interactions','status':'UNAPPROVED_IN_V06','evidence':['critic_evidence/rig_v05/root_web_review/Independent-Root-Web-Review.md']},
 {'id':'explicit_walk_run_transitions','status':'UNTESTED_ON_V06_DEFERRED_TO_FINAL_CANDIDATE','evidence':[]},
 {'id':'native_pbr_and_reimport_visual_parity','status':'UNTESTED_ON_V06_DEFERRED_TO_FINAL_CANDIDATE','evidence':[]},
 {'id':'game_runtime_integration','status':'OUT_OF_AUTHORIZED_EXPERIMENT_SCOPE','evidence':[]},
 {'id':'whole_character_release','status':'NOT_APPROVED','evidence':[]}]
ledger={'schema':'havenline-independent-body-component-ledger-v1','candidate':{'path':str(candidate.relative_to(ROOT)),'sha256':SHA},'independent_critic':'/root/rig_critic','auxiliary_forward_reviewer':'/root/pipeline_research','status':'BODY_COMPONENT_RETAIN_FOR_COMBINED_RETEST','body_component_motion_score':9.5,'whole_character_score':None,'release_approved':False,'threshold':{'strictly_greater_than':9.0,'motion_minimum':9.5,'target':10},'parts':parts,'clips':clips,'body_review_clips':body_clips,'all_skin_joints':joint_names,'checks':checks,'global_checks':global_checks,'score_meaning':'9.5 is limited to the supplied five-clip body locomotion/deep-knee component. Missing or unapproved hand, transition, native-render and final combined gates prohibit a whole-character pass.','observed_full_cycle_sequences':44,'observed_frame_captures':2460,'review_method':'Chronological actual rendered-frame inspection, not a claim of realtime MP4 playback; playable MP4s retained.'}
(HERE/'whole-rig-ledger.json').write_text(json.dumps(ledger,indent=2)+'\n')
report='''# Independent v06 body review

## Disposition

**Retain this body component for the final combined rig: 9.5/10 for the five supplied body clips. The whole character is not approved.** The body review found no remaining practical visual blocker in Walk, WalkForward, the moderate Run, RunForward, or the separate 115° DeepKneeProbe. The original high-thigh Run remains rejected and is not covered by this result. The final hand, explicit transition, native PBR/reimport and combined-export gates remain open.

This is an independent review by `/root/rig_critic`, with a separate auxiliary Forward-sequence inspection by `/root/pipeline_research`. No model, skin or animation was changed by the critic. The score meets the bounded body component threshold of at least9.5 and strictly above9.0; it is not an averaged character-release score. Target10 is not claimed because localized cloth overlap, strain and sole-material motion remain measurable.

## Exact identity and scope

Candidate: `local_rig/character1-slender-body-trial-v06.glb`  
SHA256: `c7b0a9d3aeeb397cbc3ca3cc259523a9e762bde6a59491da4b75e71fcea910a8`.

The character is the selected Meshy source A, ID`01a011c7-d13a-74a3-aff4-45e8890012d9`, original SHA`a856ed67ed2244cce93b683efd9096f5d6323d45718c6a0df68b5c166ec83634`. Original source bytes remain untouched. The bounded hand-slot repair v02 is SHA`fb5ad2c0146b768908c5829c7520c8eba19f11bdf00afe0f31b463f0fef85929`; the combined rig preserves its geometry, normal, UV, image and material data. No garment topology split was selected. This is a locally fitted copy, not a newly successful Meshy auto-rig and not an active game replacement.

The body trial has90 skin joints,104,582 accessor rows/104,416 referenced rows and185,450 triangles. Its authored body inputs are the selected continuous hip v02, arm midbend v02, moderate Run trial02, boot support and DeepKneeProbe. The old FingerProbe and old HandRanges in this particular export remain explicitly unapproved. Merely retaining those clips does not certify their functions or old thumb paths.

## Evidence actually inspected

All44 complete body view sequences were inspected chronologically: Walk10views×36frames, Run10×24, DeepKneeProbe10×144, WalkForward7×36, RunForward7×24, totaling2,460 actual rendered frames. Walk, Run and DeepKnee have front, back, both sides, front/rear quarter, and four leg closeups. Forward clips add intended Root travel, fixed-world ground ticks and front/both-side whole-body plus four leg views. The auxiliary reviewer inspected all14 Forward sheets/420frames and verified every source-frame hash against the manifest.

Additional actual evidence comprises80 preflight views,24 waist/axilla before/after views,30 independent deep-contact context/focus views,148 left/right knee approach-and-release closeups,12 exposed axilla comparison views plus74 chronological Walk axilla closeups, and88 fixed-world Walk rollover closeups. These are full-mesh renders cropped by camera; no contacting geometry was removed. The reports distinguish textured views from diagnostic triangle colors. Playable MP4s are retained, but the completed inspection method was chronological rendered-frame inspection, not a claim of realtime video playback.

The CPU renderer uses the original base-color image, UVs and normals. Native PBR appearance/reimport is a separate final-candidate gate; these renders do not substitute for that test.

## Body motion and contact

The character retains a coherent padded silhouette through the supplied cycles. The moderate Run reads as a modest stylized jog; knees recover behind the body instead of the rejected crouched high-thigh motion. Arm clearance is visibly broad but stable. Coat hem, belt, sleeves, knee pads, trouser pockets and boot shafts stay coherent in the inspected full sequences. No gross clipping, broken attachment, collapsing knee pad or visible loop pop was found in the approved body scope.

An independent channel sampler, hierarchy evaluator and per-influence skin sum replayed the exported GLB. Across12 full-surface comparison poses it agreed with the pinned renderer within0.042µm. The separate body scanner completed1,543/1,543 poses at all authored key times plus at least120Hz, against all185,450 triangles, with no recorded nonfinite or degenerate-coverage gaps. All12,610 exact-position seam pairs stayed coincident.

| Exact-export observation | Walk / WalkForward | Run / RunForward | DeepKneeProbe |
|---|---:|---:|---:|
| Duration |1.200000048s|0.800000012s|6s|
| Root travel in Forward copy |0.774193525m|1.190476179m|0m|
| Root-travel-removed endpoint error |≤57.7nm|≤88.7nm|0m|
| Lowest independently sampled boot clearance |0.3335mm|0.3846mm|0.4997mm from full body scan|
| Actual low-band material displacement, L/R |5.222/5.456mm|2.406/1.909mm|not a walking-stance measurement|
| Stance knee maximum, L/R |48.831/48.810°|37.397/37.391°|separate115° test retained|
| Swing knee maximum, L/R |67.073/67.114°|68.487/68.530°|separate115° test retained|

The sole measurements track the same actual material row while it stays within0.2mm of that frame's lowest sole point and allow rolling contact to pass between rows. They do not use hovering pure-Toe anchors as a contact proof. The full-stance measurement grid differs from the earlier toe-off-only trial report; those values must not be described as identical tests. The largest sampled instantaneous low-point speed in Run occurs at heel strike, where accumulated displacement is small, rather than establishing sustained skating.

All88 fixed-world Walk toe-roll closeups were inspected, including the right stance crossing the loop with only the declared Root travel continued. Both boots show heel rise, forefoot support and release without conspicuous whole-foot skating. The auxiliary Forward reviewer independently reached the same practical observation at full-clip scales. The nonzero material motion is retained, so this is not a zero-slip or friction-simulation certificate. Natural stiff winter-boot forefoot roll is present; no invented requirement for exaggerated sole bending was applied.

The in-place Walk and Run endpoint surface differences are about2.3e−16m. One-sided velocity differences shrink with the sampling interval: Run0.0736m/s at1/120s becomes0.000096m/s at1e−5s, and Walk0.0191 becomes0.0000225m/s. The larger finite-interval differences are not evidence of a persistent loop-join velocity jump. Full-cycle views show no corresponding pop.

## Retained localized surface findings

### Posterior knee cloth at115°

Both deep bends retain real rear-thigh/lower-leg intersections. They were independently reproduced from the frozen candidate, with finite-face footprints and sampled line-of-sight views. Left faces116024/129478 at1.466666698s have a3.036mm intersection segment and roughly2.43–2.87mm minority finite-plane straddles; left114316/130569 at1.433333278s have a5.964mm segment and roughly1.17–1.22mm minority straddles. Right122459/139566 at4.466666698s has a1.970mm segment and roughly2.72–2.83mm minority straddles. Segment length is not penetration depth, and these local signed offsets are not a global-volume penetration calculation.

All ten complete DeepKnee view sequences,30 targeted static views and148 fixed-camera entry/exit closeups show these regions closing and reopening as compressed trouser folds. No exposed protruding lip, open tear or temporal pop was found. They are **nonblocking practical cloth-appearance residuals at the supplied probe**, not absence-of-intersection claims. Preserve115° knee articulation; reducing its range is not a justified repair. This does not approve the rejected high-thigh Run or arbitrary combinations of hip and knee flexion.

### Left axilla support boundary

At Walk0.725000024s, edge20524/21091 grows from2.9576mm to12.1573mm, compared with8.9233mm in v05. Run reaches12.2290mm at0.541667s. This is real localized strain, not a falsely reported seam split.

The exact Walk witness was independently checked with72 ray directions. Two distinct views expose all sampled edge endpoints and midpoint, avoiding the cuff occlusion in some preliminary angles. Twelve rest/v05/v06 textured/diagnostic views and74 full-Walk closeups show a small changed side-panel bulge with a continuous seam and smooth motion. No open tear, sharp protruding lip or pop appears. It is a **nonblocking localized padded-coat deformation residual** in this body component; the measured extension stays in the evidence.

### Waist and inherited folds

Walk0.683333337s pair65609/176798 is present in v05 at the same pose. Its4.476mm segment has only about0.155/0.189µm finite minority straddles, and v05/v06 witness positions agree within about0.9nm. Twelve actual context views show the same gathered waist fold without an exposed lip or tear. Existing rest hood/belt/boot-layer contacts also remain recorded. None were silently removed from the scanner merely for existing at rest.

## Explicit remaining gates

- This report does not approve v06 FingerProbe, old HandRanges, all finger root/cap contacts or functional thumb interactions. Those require the new exported hand candidate.
- Walk↔Run crossfades were not approved on v06. Explicit final-candidate transition captures, floor handling and self-contact review remain required; arbitrary phase/runtime transitions are not implied.
- Native PBR appearance, reimport parity and final combined-body/hand export acceptance remain required on the current candidate hash.
- No game runtime, arbitrary world speed, foot-locking system or active asset replacement is approved.

The complete60-part ×7-clip ×4-check ledger keeps these untested/deferred entries visible and inventories all90 joints. A later candidate may reuse this evidence only after exact relevant geometry, named skin transforms and sampled posed-surface equivalence have been demonstrated; the new hand surfaces must be freshly reviewed.

## Durable evidence index

- `critic_evidence/rig_v06/cycle-manifest.json` and `cycles/`:44 sequences, chronological sheets and playable videos.
- `critic_evidence/rig_v06/forward_auxiliary_review/Independent-Forward-Auxiliary-Review.md`: separate14-sequence inspection.
- `critic_evidence/rig_v06/independent_motion/independent-motion-contact-and-loops.json`: independent exact-export sampler, sole tracking and loop observations.
- `critic_evidence/rig_v06/deep_knee_contact_context/` and `deep_knee_right_contact_context/`: finite-face and exposure evidence.
- `critic_evidence/rig_v06/deep_knee_contact_sequence/` and `deep_knee_right_contact_sequence/`: complete local contact entry/exit.
- `critic_evidence/rig_v06/witness_context/` and `axilla_exposed_sequence/`: exact waist and axilla comparisons.
- `critic_evidence/rig_v06/walk_rollover_fixed_world/`: fixed-world actual sole-roll evidence.
- `evidence/rig_v06/dense_body_scan/`: full surface results and raw per-pose events; discrete coverage is not a proof between samples.
- `evidence/rig_v06/img2_export_parity/comparison.json` and `export-mechanics.json`: source/payload preservation.
- `critic_evidence/rig_v06/whole-rig-ledger.json` and `review-checkpoint.json`: bounded pass and remaining gates.
'''
(HERE/'Independent-V06-Body-Review.md').write_text(report)
evidence_paths=[
 'critic_evidence/rig_v06/Independent-V06-Body-Review.md','critic_evidence/rig_v06/whole-rig-ledger.json','critic_evidence/rig_v06/cycle-manifest.json',
 'critic_evidence/rig_v06/forward_auxiliary_review/Independent-Forward-Auxiliary-Review.md','critic_evidence/rig_v06/independent_motion/independent-motion-contact-and-loops.json',
 'critic_evidence/rig_v06/deep_knee_contact_context/independent-deep-knee-context.json','critic_evidence/rig_v06/deep_knee_right_contact_context/independent-deep-knee-context.json',
 'critic_evidence/rig_v06/deep_knee_contact_sequence/manifest.json','critic_evidence/rig_v06/deep_knee_right_contact_sequence/manifest.json',
 'critic_evidence/rig_v06/axilla_exposed_sequence/manifest.json','critic_evidence/rig_v06/walk_rollover_fixed_world/manifest.json',
 'evidence/rig_v06/dense_body_scan/summary.json','evidence/rig_v06/dense_body_scan/structure.json','evidence/rig_v06/export-mechanics.json']
checkpoint={'schema':'havenline-body-review-checkpoint-v1','candidate_sha256':SHA,'source_sha256':'a856ed67ed2244cce93b683efd9096f5d6323d45718c6a0df68b5c166ec83634','status':'BODY_COMPONENT_RETAIN_FOR_COMBINED_RETEST','body_component_motion_score':9.5,'whole_character_score':None,'release_approved':False,'parts':len(parts),'skin_joints':len(joint_names),'part_clip_checks':len(checks),'body_pass_checks':sum(x['status']=='PASS_BOUNDED_BODY_COMPONENT'for x in checks),'deferred_or_untested_checks':sum(x['status']!='PASS_BOUNDED_BODY_COMPONENT'for x in checks),'full_cycle_view_sequences_inspected':44,'full_cycle_actual_frames_inspected':2460,'body_scan_poses_completed':1543,'body_scan_poses_required':1543,'extra_views':{'preflight':80,'waist_axilla_initial':24,'deep_static_context':30,'deep_entry_exit':148,'axilla_exposed_comparison':12,'axilla_full_walk':74,'walk_rollover':88},'remaining_gates':['new exported functional hand full motion and surface contact','explicit final Walk/Run transition review','native PBR/reimport parity','final combined candidate full acceptance'],'next_action':'Review exact v07; prove body equivalence before bounded evidence transfer, freshly inspect hand and integration.','evidence':[{'path':p,'sha256':digest(p)}for p in evidence_paths],'candidate_unchanged':digest(str(candidate.relative_to(ROOT)))==SHA}
(HERE/'review-checkpoint.json').write_text(json.dumps(checkpoint,indent=2)+'\n')
print(json.dumps({'report_sha256':digest('critic_evidence/rig_v06/Independent-V06-Body-Review.md'),'ledger_sha256':digest('critic_evidence/rig_v06/whole-rig-ledger.json'),'checkpoint_sha256':digest('critic_evidence/rig_v06/review-checkpoint.json'),'part_count':len(parts),'body_pass_checks':checkpoint['body_pass_checks'],'deferred_or_untested_checks':checkpoint['deferred_or_untested_checks']}))
