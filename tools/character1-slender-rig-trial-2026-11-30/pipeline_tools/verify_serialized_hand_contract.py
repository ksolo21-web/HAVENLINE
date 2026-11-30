#!/usr/bin/env python3
"""Check exported hand drivers, skin, endpoint gaps and staged timing.

This is a mechanical check against the frozen functional contract, not a
visual approval of the author's motion. Actual serialized GLB interpolation
and skin are used for all measured exported surfaces.
"""
from pathlib import Path
import argparse
import hashlib
import json
import sys
import numpy as np
from scipy.spatial.transform import Rotation

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'pipeline_tools/deps'))
from render_glb import GLB

BASE = ROOT / 'evidence/rig_v05/functional_thumb_opposition'


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def descriptor(path):
    p = Path(path).resolve()
    return {'path': str(p.relative_to(ROOT)), 'sha256': sha(p)}


def array_sha(array):
    return hashlib.sha256(np.ascontiguousarray(array).tobytes()).hexdigest()


def group_angle(first, second):
    a = Rotation.from_quat(np.asarray(first).reshape(-1, 4))
    b = Rotation.from_quat(np.asarray(second).reshape(-1, 4))
    return float(np.linalg.norm((a.inv() * b).as_rotvec(), axis=1).max())


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--candidate', type=Path, required=True)
    ap.add_argument('--expected-sha256', required=True)
    ap.add_argument('--out', type=Path, required=True)
    args = ap.parse_args()
    args.candidate = args.candidate.resolve()
    args.out = args.out.resolve()
    args.out.mkdir(parents=True, exist_ok=True)
    if (args.out / 'report.json').exists():
        raise FileExistsError(args.out / 'report.json')
    assert sha(args.candidate) == args.expected_sha256
    keys_path = BASE / 'hand_ranges_keys_v01/motion-keys.npz'
    assert sha(keys_path) == '5b60a2d10eb36dd66dd2f743aa072585ce69016bcd78600325f7a905263c0a5b'
    weights_path = BASE / 'integration_hand_mcp_v03/hand_weights_overlay.npz'
    contract_path = BASE / 'integration_hand_mcp_v03/helper_contract.json'
    assert sha(weights_path) == '8f26bbd659c5d36675b7f27ec0c3776a03e498c56efa075fbfe2cda41ebeb2d3'
    assert sha(contract_path) == '93c5f0bbb4233ba6ce2e0a2723af5a2ed558503082017d4948475e3e683e6fee'
    contacts_path = BASE / 'pip_v02_contact_retest/report.json'
    mcp_path = ROOT / 'critic_evidence/rig_v05/mcp_web_v03_component_review/numeric-report.json'
    captured_path = ROOT / 'evidence/rig_v07/serialized_hand_cycles/HandRanges/exact-phases-manifest.json'
    contract = json.loads(contract_path.read_text())
    contacts = json.loads(contacts_path.read_text())['cases']
    mcp_contacts = json.loads(mcp_path.read_text())['functionalContactPatchComparison']
    captures = json.loads(captured_path.read_text())
    assert captures['candidate_sha256'] == args.expected_sha256
    model = GLB(args.candidate)
    animation = next(i for i, a in enumerate(model.j['animations']) if a['name'] == 'HandRanges')
    anim = model.j['animations'][animation]
    node_names = {n['name']: i for i, n in enumerate(model.j['nodes']) if 'name' in n}
    parents = {c: i for i, n in enumerate(model.j['nodes']) for c in n.get('children', [])}
    actual_names = [model.j['nodes'][n]['name'] for n in model.skin['joints']]
    channels = {(model.j['nodes'][c['target']['node']]['name'], c['target']['path']): anim['samplers'][c['sampler']] for c in anim['channels']}
    with np.load(keys_path) as z:
        original_names = z['joint_names'].tolist()
        times = z['HandRanges_times'].copy()
        expected_q = z['HandRanges_rotations'].copy()
        expected_t = z['HandRanges_translations'].copy()
    assert all(s.get('interpolation', 'LINEAR') == 'LINEAR' for s in anim['samplers'])
    assert all(np.array_equal(model.acc(s['input']).reshape(-1), times) for s in anim['samplers'])
    helper_targets = {h['target'] for h in contract['transforms']}
    comparisons = []
    actual_q, actual_t = np.empty_like(expected_q), np.empty_like(expected_t)
    for i, name in enumerate(original_names):
        for path, expected, dest in [('rotation', expected_q, actual_q), ('translation', expected_t, actual_t)]:
            values = model.acc(channels[name, path]['output'])
            dest[:, i] = values
            exact = np.array_equal(values, expected[:, i])
            comparisons.append({'joint': name, 'path': path, 'byte_exact': bool(exact),
                                'declared_helper_target': name in helper_targets,
                                'max_component_difference': float(np.max(np.abs(values - expected[:, i])))})
            if not exact:
                assert name in helper_targets, 'An original non-helper motion track changed: ' + name
    exceptions = [c for c in comparisons if not c['byte_exact']]
    assert {(c['joint'], c['path']) for c in exceptions} == {(n, p) for n in ['ThumbSupport.L', 'ThumbSupport.R'] for p in ['rotation', 'translation']}
    with np.load(weights_path) as z:
        mask = z['accessor_row_mask'].astype(bool)
        remap = np.asarray([actual_names.index(n) for n in z['joint_names'].tolist()])
        assert np.array_equal(z['selected_positions'], model.pos[z['selected_rows']])
        skin_joints_exact = np.array_equal(model.joints[mask], remap[z['joints'][mask]])
        skin_weights_exact = np.array_equal(model.weights[mask], z['weights'][mask])
        assert skin_joints_exact and skin_weights_exact
    thumb_indices = [original_names.index(f'Thumb{k}.{side}') for side in ['L', 'R'] for k in [1, 2, 3]]
    finger_indices = [original_names.index(f'{digit}{k}.{side}') for side in ['L', 'R'] for digit in ['Index', 'Middle', 'Ring', 'Little'] for k in [1, 2, 3]]

    def local_driver_quaternions(t, indices):
        world = model.globals(animation, t)
        values = []
        for i in indices:
            node = node_names[original_names[i]]
            local = np.linalg.solve(world[parents[node]], world[node]) if node in parents else world[node]
            values.append(Rotation.from_matrix(local[:3, :3]).as_quat())
        return np.asarray(values)

    stages = []
    for name, start, peak, end in [('index', 5.2, 5.75, 6.3), ('little_side', 6.3, 6.85, 7.4)]:
        rows = np.flatnonzero((times >= np.float32(start)) & (times <= np.float32(end)))
        peak_row = int(np.argmin(np.abs(times.astype(float) - peak)))
        thumb_goal = actual_q[peak_row, thumb_indices]
        thumb_held = np.all(actual_q[rows][:, thumb_indices] == thumb_goal, axis=(1, 2))
        finger_active = np.any(actual_q[rows][:, finger_indices] != actual_q[0, finger_indices], axis=(1, 2))
        handoff = start + (peak-start)*.35
        return_handoff = end - (peak-start)*.35
        samples = []
        for label, t in [('start', start), ('thumb_first_handoff', handoff), ('peak', peak), ('return_handoff', return_handoff), ('end', end)]:
            qthumb = local_driver_quaternions(t, thumb_indices)
            qfingers = local_driver_quaternions(t, finger_indices)
            k = int(np.searchsorted(times, t, side='right'))
            samples.append({'label': label, 'time_s': t,
                            'stored_key_bracket_s': [float(times[max(k-1, 0)]), float(times[min(k, len(times)-1)])],
                            'maximum_thumb_angle_from_goal_rad': group_angle(qthumb, thumb_goal),
                            'maximum_thumb_angle_from_rest_rad': group_angle(qthumb, actual_q[0, thumb_indices]),
                            'maximum_finger_angle_from_rest_rad': group_angle(qfingers, actual_q[0, finger_indices])})
        stages.append({'case': name, 'start_s': start, 'peak_s': peak, 'end_s': end,
                       'whole_hand_peak_hold': False, 'nominal_thumb_first_approach_fraction': .35,
                       'nominal_thumb_first_handoff_s': handoff, 'nominal_return_handoff_s': return_handoff,
                       'first_stored_key_with_thumb_exactly_at_goal_s': float(times[rows[thumb_held][0]]),
                       'last_stored_key_with_thumb_exactly_at_goal_s': float(times[rows[thumb_held][-1]]),
                       'first_stored_key_with_nonrest_fingers_s': float(times[rows[finger_active][0]]),
                       'last_stored_key_with_nonrest_fingers_s': float(times[rows[finger_active][-1]]),
                       'samples': samples})
    grip_rows = np.flatnonzero((times >= np.float32(1.8)) & (times <= np.float32(3.6)))
    grip_peak = int(np.argmin(np.abs(times.astype(float)-2.7)))
    grip_thumb_constant = bool(np.all(actual_q[grip_rows][:, thumb_indices] == actual_q[grip_peak, thumb_indices]))
    assert grip_thumb_constant

    cases = []
    for case, t in [('index', 5.75), ('grip', 2.7)]:
        positions, normals = model.pose(animation, t)
        capture = next(f for f in captures['exact_phases'] if abs(f['time_s']-t) < 1e-10)
        assert array_sha(positions) == capture['positions_sha256']
        assert array_sha(normals) == capture['normals_sha256']
        for reference in contacts:
            if reference['case'] != case:
                continue
            side = reference['side']
            face_ids = reference['selectedFaceIds']
            triangles = positions[model.faces[face_ids]]
            centers = triangles.mean(1)
            geometric_normals = np.cross(triangles[:, 1]-triangles[:, 0], triangles[:, 2]-triangles[:, 0])
            geometric_normals /= np.linalg.norm(geometric_normals, axis=1, keepdims=True)
            gap = float(np.linalg.norm(centers[1]-centers[0]))
            mcp = next(c for c in mcp_contacts if c['case'] == case and c['side'] == side)
            cases.append({'case': case, 'side': side, 'time_s': t, 'selected_face_ids': face_ids,
                          'actual_centers_m': centers.tolist(), 'actual_geometric_normals': geometric_normals.tolist(),
                          'actual_centroid_gap_m': gap, 'frozen_mcp_contract_gap_m': mcp['afterPadGapM'],
                          'gap_difference_m': gap-mcp['afterPadGapM'],
                          'center_displacement_from_frozen_functional_patch_m': np.linalg.norm(centers-np.asarray(reference['after']['centersM']), axis=1).tolist(),
                          'outward_normal_dot': float(geometric_normals[0] @ geometric_normals[1]),
                          'target_centroid_offset_along_thumb_outward_normal_m': float((centers[1]-centers[0]) @ geometric_normals[0]),
                          'capture_pose_hash_reproduced': True})
    report = {'status': 'EXPORTED_FUNCTIONAL_CONTRACT_MECHANICALLY_REPRODUCED',
              'scope': 'Mechanical exported driver/skin/timing/target-patch check only. Not independent visual approval of the authored motion; no whole-hand or character score.',
              'inputs': [descriptor(p) for p in [args.candidate, keys_path, weights_path, contract_path, contacts_path, mcp_path, captured_path]],
              'code': descriptor(__file__), 'renderer': descriptor(ROOT / 'pipeline_tools/deps/render_glb.py'),
              'joint_count': len(actual_names), 'original_driver_key_count': len(times),
              'all_exported_sampler_times_equal_frozen_keys': True,
              'maximum_stored_key_spacing_s': float(np.diff(times.astype(float)).max()),
              'original_tracks_compared': len(comparisons), 'original_tracks_byte_exact': sum(c['byte_exact'] for c in comparisons),
              'declared_baked_helper_exceptions': exceptions, 'track_comparisons': comparisons,
              'hand_skin_rows': int(mask.sum()), 'hand_source_positions_exact': True,
              'hand_packed_joint_order_exact_after_name_remap': bool(skin_joints_exact), 'hand_packed_weights_byte_exact': bool(skin_weights_exact),
              'functional_contact_patches': cases,
              'maximum_absolute_contract_gap_difference_m': max(abs(c['gap_difference_m']) for c in cases),
              'maximum_functional_patch_center_displacement_m': max(max(c['center_displacement_from_frozen_functional_patch_m']) for c in cases),
              'grip': {'thumb_prepare_s': [1.6, 1.8], 'thumb_hold_s': [1.8, 3.6], 'thumb_release_s': [3.6, 3.8],
                       'all_thumb_driver_keys_during_hold_identical': grip_thumb_constant, 'finger_full_closure_peak_s': 2.7},
              'opposition_stages': stages,
              'timing_precision_note': 'The intended stage handoff is not generally a stored 120 Hz key. Actual glTF LINEAR/shortest-arc interpolation overlaps the last tiny thumb approach and first tiny finger movement within the single bracketing key interval. Exact sampled angles and brackets are retained, not rounded to an ideal strict stage boundary.',
              'contact_metric_note': 'Gaps are distances between the same preselected target-triangle centroids used by the frozen functional contract. They are approximately 1 mm clearance targets, not a claim of literal skin-to-skin contact, solid penetration depth, or whole-surface clearance. The complete collision scan is separate.',
              'candidate_unchanged': sha(args.candidate) == args.expected_sha256}
    assert report['candidate_unchanged']
    (args.out / 'report.json').write_text(json.dumps(report, indent=2, allow_nan=False) + '\n')
    print(json.dumps({'out': str(args.out.relative_to(ROOT)), 'track_exact': report['original_tracks_byte_exact'],
                      'declared_helper_exceptions': len(exceptions), 'maximum_gap_delta_m': report['maximum_absolute_contract_gap_difference_m'],
                      'contact_gaps_mm': {c['case']+'_'+c['side']: c['actual_centroid_gap_m']*1000 for c in cases}}), flush=True)


if __name__ == '__main__':
    main()
