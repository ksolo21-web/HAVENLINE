#!/usr/bin/env python3
"""Freeze independent observations; this script does not inspect images for the critic."""
from pathlib import Path
import hashlib
import json

R = Path(__file__).resolve().parents[2]
OUT = R / 'critic_evidence/rig_v07'

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def ref(rel):
    path = R / rel
    return {'path': rel, 'sha256': sha(path)}

expected = {
    'local_rig/character1-slender-rig-v07.glb': '7b3f2a76b1a203133c0ef8a2d7bc978851c294c363c5781c4f6b5a6a3c72a61f',
    'evidence/rig_v07/cap_uv_repair/v02/cap-uv-trial.glb': 'f7816e3e6a611b7ba46518b8d93d74939781ae3147d58767f97dedd3952023a5',
    'critic_evidence/rig_v07/hand-cycle-review-progress.json': '9b8cd77856b4c23fcc80707445d13408c2a4c53818f4532fedd3dcf644f44330',
    'critic_evidence/rig_v07/cap-uv-v02-evidence-transfer.json': '9ded217db6824d83ac275ddfcff7580e43124283e36de636ebfaa9fdd41a3350',
    'evidence/rig_v07/exported_functional_contract/report.json': '8c968a6476063c1bbc679b5664613838740afb6872b1840bed77c553b121bf69',
}
for rel, h in expected.items():
    assert sha(R / rel) == h, (rel, 'frozen input hash mismatch')

coverage = json.loads((OUT / 'hand-cycle-review-progress.json').read_text())
images = []
for name in ['L_allcurl_palm', 'R_allcurl_palm', 'L_allcurl_back', 'R_allcurl_back', 'L_allcurl_edge', 'R_allcurl_edge']:
    rel = 'evidence/rig_v07/cap_uv_repair/v02/native_pbr/views/' + name + '.png'
    images.append({**ref(rel), 'independently_inspected': True,
        'observation': ('Three conspicuous pale flat inner-wall ribbons against dark outer leather. This remains an appearance defect.'
                        if name.endswith('palm') else
                        'Finger silhouettes remain continuous in this view; no detached wall or floating fin is established by this image.')})

appearance = {
    'status': 'FAIL_VISIBLE_CAP_WALL_APPEARANCE',
    'scope': 'Independent component appearance review of the actual UV-v02 PBR combined-curl captures only.',
    'candidate': ref('evidence/rig_v07/cap_uv_repair/v02/cap-uv-trial.glb'),
    'physical_baseline': ref('local_rig/character1-slender-rig-v07.glb'),
    'independent_physical_transfer_proof': ref('critic_evidence/rig_v07/cap-uv-v02-evidence-transfer.json'),
    'reviewed_images': images,
    'appearance_score_0_to_10': 7.0,
    'score_explanation': 'The original leather and continuous finger contours remain, but both palms contain repeated obvious flat pale cap ribbons. A mandatory visible-appearance defect prevents a pass regardless of otherwise coherent motion.',
    'cause_status': 'Unresolved. UV-only palette/charts were insufficient. Controlled material-normal-map and cap-boundary-normal comparisons are needed before attributing the bright ribbons to vertex normals, tangent-space shading, or geometry.',
    'next_bounded_retest': 'Use the same actual pose, camera and light for original-PBR, no-normal-map diagnostic and any cap-normal-only proposal. Preserve all original surfaces/attributes except explicitly declared added-cap attributes. Recheck palms, backs, edges, isolated curls and full closure; do not reduce articulation to hide the issue.',
    'appearance_approved': False,
    'whole_hand_approved': False,
    'whole_rig_approved': False,
}
(OUT / 'cap-uv-v02-native-appearance-review.json').write_text(json.dumps(appearance, indent=2) + '\n')

manifest = {
    'status': 'VISUAL_CYCLE_COVERAGE_COMPLETE_APPEARANCE_FAILED_OTHER_GATES_PENDING',
    'candidate': ref('local_rig/character1-slender-rig-v07.glb'),
    'reviewer_role': 'Independent critic, not the motion/skin/cap builder.',
    'coverage_record': ref('critic_evidence/rig_v07/hand-cycle-review-progress.json'),
    'reviewed_complete_view_sequences': coverage['reviewed_complete_view_sequences'],
    'reviewed_chronological_pose_views': coverage['reviewed_chronological_pose_views'],
    'additional_exact_phase_coverage': coverage['additional_exact_phase_coverage'],
    'observations': coverage['observations'],
    'visual_method': 'Every chronological 24 Hz pose was inspected in the six recorded camera views. These are actual serialized-GLB frames, with separately inspected exact extrema. This does not claim literal real-time MP4 playback or continuous-time proof.',
    'functional_contract_mechanical_evidence': ref('evidence/rig_v07/exported_functional_contract/report.json'),
    'functional_contact_limit': 'Recorded approximately 1 mm gaps are distances between preselected triangle centroids, not literal skin contact or a whole-surface clearance certificate. Little-side motion does not reach the Little pad; no external prop grip is included.',
    'appearance_retest': ref('critic_evidence/rig_v07/cap-uv-v02-native-appearance-review.json'),
    'remaining_mandatory_gates': coverage['open_gates'],
    'whole_hand_score': None,
    'whole_hand_approved': False,
    'whole_rig_approved': False,
}
(OUT / 'hand-visual-findings-checkpoint.json').write_text(json.dumps(manifest, indent=2) + '\n')

md = '''# Independent V07 hand visual findings

## Disposition

**Full hand-cycle visual coverage is complete. The hand is not approved.** The stored V07 motion shows coherent isolated fingers, bilateral curl, functional hand states and wrist return in the inspected sequences. A concrete appearance defect remains on the added glove walls. Dense final-export contact classification, declared locomotion-transition review and the final combined ledger are separate mandatory gates.

This is an independent critic record, not builder self-approval. It binds `local_rig/character1-slender-rig-v07.glb`, SHA256 `7b3f2a76b1a203133c0ef8a2d7bc978851c294c363c5781c4f6b5a6a3c72a61f`. No source, candidate, skin or animation was modified during this review.

## Actual visual coverage

| Clip | Actual chronological times | Views at each time | Pose-view captures inspected |
|---|---:|---:|---:|
| FingerProbe, 0–8 s | 193 | 6 | 1,158 |
| HandRanges, 0–9.4 s | 227 | 6 | 1,362 |
| Total | 420 | 12 complete view sequences | 2,520 |

Each clip was examined from both hands' palmar, oblique and edge cameras. The camera envelopes contain the entire hand, wrist and cuff context. The captures evaluate the actual 120-joint serialized GLB, including stored helper tracks. They are not analytic pre-export poses.

I inspected every chronologically presented pose at 24 Hz, plus the actual isolated and functional extrema. FingerProbe's exact 8 s endpoint sheets supplied the final time after chronological frames 0–191. All 78 FingerProbe exact-phase views were inspected. For HandRanges, 144 separate exact-phase views were inspected; its six endpoint views were already covered chronologically. The evidence log records precisely which sheets were opened. This method is a complete sampled chronological visual review; it does not claim literal real-time MP4 playback or continuous-time visibility.

## Motion observations

**FingerProbe:** all ten isolated digit pulses have coherent entry and release. The active digit bends independently, with no additional gross neighboring-digit drag, detached inner wall, visible joint collapse or temporal pop found at these capture scales. Bilateral combined curl at 7.1 s and the return remain coherent in all six views. The padded phalanges retain a readable curved profile. The light cap strips become more exposed as the fingers curl, but do so continuously rather than appearing for a single frame.

**HandRanges:** partial curl, the relaxed fist, spread, staged Index opposition, Little-side motion and wrist rotation return coherently to rest. The actual Index and fist extrema and their approach/return samples were also examined in all six views. I found no additional gross collapse, visible temporal pop, or separated cuff in these captures. The wrist state exposes the dorsal fingers while the knit cuff and outer sleeve remain visually continuous.

The thumb approaches the authored Index and fist targets without apparent tunneling at the inspected scale. Little-side opposition is a meaningful movement toward that side using the thumb chain; it does **not** reach the Little pad. No object grasp, prop retention or arbitrary grip is included in the approved task evidence so far.

These visual observations do not certify unsampled physical clearance. Current local root/PIP contact witnesses remain subject to the complete final-export collision review and their actual visible context.

## Mechanical functional checks supplied independently of visual judgment

The exported functional-contract report mechanically reproduces the selected target triangles and staged keys from the stored GLB. Its reported target-centroid gaps are:

| State | Left | Right |
|---|---:|---:|
| Index approach at 5.75 s | 0.970244 mm | 0.999308 mm |
| Fist at 2.7 s | 0.974367 mm | 0.999999 mm |

These are approximately 1 mm distances between the same preselected triangle centroids. They are not literal skin-to-skin contact, solid penetration depth or a whole-surface clearance certificate. Their difference from the frozen targets is at most 3.465 nm, with target-center displacement at most 27.298 nm. All 8,670 named hand skin rows and all 1,129 authored times reproduce the frozen contract. Of 156 original tracks, 152 are byte-identical; the four declared ThumbSupport translation/rotation tracks are the documented exceptions.

The staged Index handoff is not an ideal zero-overlap event at an arbitrary time: the report retains the single-key interpolation overlap at 5.3925 s, with 0.004122° remaining thumb approach and 0.007684° finger departure. I do not round this into a strict temporal-separation claim. The observed motion is smooth in the actual captures.

## Glove-wall appearance: failed UV-v02 retest

The original V07 cap attribution traced the exposed strips to 1,271 added inner-wall triangles and their authored attributes. Their original mapping used one constant UV sample per slot. Those walls are not source glove surfaces, and the current material defect is not excused by preserving the original image bytes.

I independently inspected all six native PBR UV-v02 combined-curl views: left/right palms, backs and edges. Both palms still show three conspicuous pale, flat ribbons between the dark leather fingers. The dorsal/edge views retain continuous contours; these images do not establish detached fins. The appearance remains artificial and blocks the material gate.

**Bounded cap-appearance score: 7.0/10 — FAIL.** This score applies only to this rendered appearance component, not the complete character or hand motion. The visible repetition and mismatch prevent a pass even though the finger motion is coherent. No whole-hand score or approval is issued while the remaining mandatory gates are open.

The UV-v02 candidate is `evidence/rig_v07/cap_uv_repair/v02/cap-uv-trial.glb`, SHA256 `f7816e3e6a611b7ba46518b8d93d74939781ae3147d58767f97dedd3952023a5`. My independent transfer proof verifies that all 66,961,672 original binary bytes, deformation semantics, geometry, normals, skin, animation, original materials/images and all noncap UV rows remain exact. Only the 1,390 cap UV rows change. Thus V07 physical contact and motion evidence transfer to this exact trial; shading evidence does not. UV changes can also affect normal-map tangent construction.

A darker chart is insufficient on its own. The next bounded diagnostic should compare original PBR with a no-normal-map control and measure the cap-to-outer-surface normal discontinuity, using the same actual pose, camera and lighting. Any cap-normal-only trial must preserve original outer normals, geometry, UVs, skin and animation and receive fresh PBR review. The current captures do not isolate the cause well enough to authorize geometry surgery or articulation reduction.

## Remaining acceptance gates

- Complete current-export dense hand and integration contact classification, with actual visible context for retained root/PIP events.
- Corrected cap appearance in actual CPU and native PBR views, including curls and functional states.
- Four explicitly declared Walk/Run transition visual and collision checks, preserving any raw-floor failure and the exact scope of a separate grounding mixer.
- Final native/export evidence and the complete current-hash whole-rig ledger.

The original Meshy source and active game remain unchanged. This report neither approves arbitrary poses/transitions nor replaces the active character.

## Evidence index

- `hand-cycle-review-progress.json`: complete inspected-sheet/time/hash ledger.
- `hand-visual-findings-checkpoint.json`: resumable scope, observations and open gates.
- `cap-uv-v02-native-appearance-review.json`: six-image PBR evidence and failed appearance disposition.
- `cap-uv-v02-evidence-transfer.json`: independent exact physical transfer proof.
- `cap_attribute_trace/cap-attribute-provenance.json`: actual exposed-face/attribute provenance.
- `../../evidence/rig_v07/exported_functional_contract/report.json`: mechanical contact/key verification, separate from visual approval.
'''
(OUT / 'Independent-V07-Hand-Visual-Findings.md').write_text(md)
for name in ['cap-uv-v02-native-appearance-review.json', 'hand-visual-findings-checkpoint.json', 'Independent-V07-Hand-Visual-Findings.md']:
    print(name, sha(OUT / name))
