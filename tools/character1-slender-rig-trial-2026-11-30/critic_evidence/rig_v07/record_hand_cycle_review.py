"""Write the critic's actually inspected capture coverage, not an automated pass."""
import hashlib
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = Path(__file__).resolve().parent
COMPLETE_VIEWS = {
    'FingerProbe': ['L_palmar', 'R_palmar', 'L_oblique', 'R_oblique', 'L_edge', 'R_edge'],
    'HandRanges': ['L_palmar', 'R_palmar', 'L_oblique', 'R_oblique', 'L_edge', 'R_edge'],
}

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

records = []
for clip, views in COMPLETE_VIEWS.items():
    manifest_path = ROOT / 'evidence/rig_v07/serialized_hand_cycles' / clip / 'manifest.json'
    manifest = json.loads(manifest_path.read_text())
    exact_path = manifest_path.with_name('exact-phases-manifest.json')
    exact = json.loads(exact_path.read_text())
    for view in manifest['views']:
        name = view['side'] + '_' + view['view']
        if name not in views:
            continue
        selected = list(view['chronological_sheets'])
        endpoint_substitute = None
        if clip == 'FingerProbe':
            # The six 8.0 s exact endpoint images were inspected separately.
            selected = [p for p in selected if p['first_frame'] != 192]
            endpoint_substitute = next(p for p in exact['sheets'] if p['view'] == name and p['times_s'] == [8.0])
            selected.append(endpoint_substitute)
        for p in selected:
            assert sha(ROOT / p['path']) == p['sha256'], p['path']
        records.append({
            'clip': clip, 'view': name,
            'inspected_times_s': manifest['frame_times_s'],
            'inspected_pose_view_count': manifest['frames_per_view'],
            'actual_inspected_sheets': selected,
            'endpoint_substitution': endpoint_substitute,
            'manifest': str(manifest_path.relative_to(ROOT)),
            'manifest_sha256': sha(manifest_path),
            'method': 'Independent visual inspection of every chronologically presented actual pose at 24 Hz, including the endpoint. This record does not claim real-time MP4 playback.',
        })

result = {
    'candidate': 'local_rig/character1-slender-rig-v07.glb',
    'candidate_sha256': '7b3f2a76b1a203133c0ef8a2d7bc978851c294c363c5781c4f6b5a6a3c72a61f',
    'status': 'INDEPENDENT_REVIEW_IN_PROGRESS_APPEARANCE_BLOCKED',
    'whole_hand_approved': False,
    'whole_rig_approved': False,
    'score': None,
    'coverage': records,
    'reviewed_complete_view_sequences': len(records),
    'required_hand_view_sequences': 12,
    'reviewed_chronological_pose_views': sum(x['inspected_pose_view_count'] for x in records),
    'required_chronological_pose_views': 2520,
    'additional_exact_phase_coverage': {'FingerProbe': {'views': COMPLETE_VIEWS['FingerProbe'], 'poses_per_view': 13, 'pose_views': 78}, 'HandRanges': {'views': COMPLETE_VIEWS['HandRanges'], 'separately_inspected_exact_phases_per_view': 24, 'separately_inspected_pose_views': 144, 'endpoints_already_inspected_in_chronological_capture': 6, 'total_exact_phase_time_coverage': 150}},
    'observations': [
        'FingerProbe: all ten isolated digit pulses and bilateral combined curl are visually coherent through entry and release in all six views. No additional gross cross-digit drag, detached wall, visible joint collapse or temporal pop was found at the inspected scales.',
        'The added inner cap walls expose flat brown strips in isolated Middle/Ring curls and combined curl. Their appearance varies continuously with pose; the material treatment is a concrete unresolved appearance defect.',
        'HandRanges: partial curl, fist, spread, staged Index opposition, Little-side motion and wrist turn return coherently to rest in all six complete views. The actual Index/fist and staged approach/return extrema were also inspected in all six views. No additional gross collapse, visible temporal pop, or separated cuff was found. These observations do not certify unsampled physical clearance.',
        'Little-side opposition is an approach toward that side, not a claim of thumb-to-Little pad contact. No external prop grip is included.',
    ],
    'appearance_blocker_evidence': 'critic_evidence/rig_v07/cap_attribute_trace/cap-attribute-provenance.json',
    'open_gates': ['Dense current-export hand and integration contact disposition', 'Corrected cap material appearance in CPU and native PBR', 'Four declared transition visual/collision review', 'Final export/native evidence and complete whole-rig ledger'],
}
assert sha(ROOT / result['candidate']) == result['candidate_sha256']
destination = OUT / 'hand-cycle-review-progress.json'
destination.write_text(json.dumps(result, indent=2) + '\n')
print(json.dumps({'path': str(destination.relative_to(ROOT)), 'sha256': sha(destination), 'complete_sequences': len(records), 'reviewed_pose_views': result['reviewed_chronological_pose_views']}))
