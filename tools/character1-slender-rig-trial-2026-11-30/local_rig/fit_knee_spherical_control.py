#!/usr/bin/env python3
"""Virtual knee-group spherical control on immutable v06 exported bytes.

No geometry accessor, skin weights, animation channel or candidate is written.
Only separately labelled virtual posed surfaces and diagnostic records result.
"""
import os
for key in ('OMP_NUM_THREADS', 'OPENBLAS_NUM_THREADS', 'MKL_NUM_THREADS', 'NUMEXPR_NUM_THREADS'):
    os.environ[key] = '1'
import argparse
from collections import Counter
import hashlib
import json
from pathlib import Path
import sys
import time

import numpy as np
from scipy.spatial.transform import Rotation

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'pipeline_tools'))
from offline_skin_scan import GLB, coincident_pairs
import final_candidate_scan as scan
import triangle_collision as collision

CANDIDATE_SHA = 'c7b0a9d3aeeb397cbc3ca3cc259523a9e762bde6a59491da4b75e71fcea910a8'
RIG_SHA = '09e8205ff3dd177dfe98c8b8ca79911e2f6d451aae5efc4eeba7e2f6f1f142ea'


def spherical_pose(model, definitions, animation, time_s):
    positions, base_normals = model.pose(animation, time_s)
    result = positions.copy()
    globals_ = model.globals(animation, time_s)
    mats = globals_[model.skin['joints']] @ model.ibm
    gram = np.einsum('nji,njk->nik', mats[:, :3, :3], mats[:, :3, :3])
    if np.max(np.abs(gram - np.eye(3))) > 1e-8:
        raise ValueError('Spherical control requires rigid rotation skin matrices')
    raw_normals = np.zeros_like(model.norm, dtype=np.float64)
    for slot in range(4):
        rotations = mats[model.joints[:, slot], :3, :3]
        raw_normals += model.weights[:, slot, None].astype(float) * np.einsum('vij,vj->vi', rotations, model.norm)
    names = [model.j['nodes'][n]['name'] for n in model.skin['joints']]
    authored = {d['name']: d for d in definitions['joints']}
    modified_rows, notes = np.zeros(len(result), bool), []
    for side in ('L', 'R'):
        group = [names.index(n + '.' + side) for n in ('UpperLeg', 'KneeSupport', 'LowerLeg')]
        weights = np.column_stack([np.where(model.joints == joint, model.weights.astype(float), 0.).sum(1)
                                   for joint in group])
        total = weights.sum(1)
        fraction = np.divide(.5 * weights[:, 1] + weights[:, 2], total,
                             out=np.zeros_like(total), where=total > 0)
        pivot = np.array(authored['LowerLeg.' + side]['rest_translation'], dtype=np.float64)
        upper = globals_[model.skin['joints'][group[0]], :3, :3]
        lower = globals_[model.skin['joints'][group[2]], :3, :3]
        origin = globals_[model.skin['joints'][group[2]], :3, 3]
        relative = Rotation.from_matrix(upper.T @ lower).as_rotvec()
        angle = float(np.linalg.norm(relative))
        # Analytically equivalent pure Upper/Lower endpoints remain bit-exact
        # to the existing evaluated surface; avoid treating IBM quantization
        # differences as a useful causal alteration outside the blend band.
        active = (total > 0) & (fraction > 0) & (fraction < 1) & (angle > 1e-10)
        indices = np.flatnonzero(active)
        source = model.pos[indices].astype(float)
        normal = model.norm[indices].astype(float)
        group_old = np.zeros_like(source)
        normal_old = np.zeros_like(normal)
        anchor_residuals = []
        for k, joint in enumerate(group):
            m = mats[joint]
            group_old += weights[indices, k, None] * (source @ m[:3, :3].T + m[:3, 3])
            normal_old += weights[indices, k, None] * (normal @ m[:3, :3].T)
            anchor_residuals.append(float(np.linalg.norm(m[:3, :3] @ pivot + m[:3, 3] - origin)))
        interpolation = Rotation.from_rotvec(fraction[indices, None] * relative[None, :])
        group_new = total[indices, None] * (interpolation.apply(source - pivot) @ upper.T + origin)
        normal_new = total[indices, None] * (interpolation.apply(normal) @ upper.T)
        result[indices] += group_new - group_old
        raw_normals[indices] += normal_new - normal_old
        modified_rows[indices] = True
        notes.append({'side': side, 'group_joint_names': [names[j] for j in group],
            'group_fraction_formula': '(.5*KneeSupport + LowerLeg)/(UpperLeg + KneeSupport + LowerLeg)',
            'source_pivot_m': pivot.tolist(), 'actual_world_origin_m': origin.tolist(),
            'actual_relative_rotation_degrees': float(np.degrees(angle)), 'modified_rows': len(indices),
            'three_existing_skin_anchor_residuals_m': anchor_residuals,
            'foreign_joint_columns_and_all_TRS': 'UNCHANGED',
            'pure_upper_lower_endpoint_rows': 'Retained bit-exact to existing evaluated positions'})
    normals = raw_normals / np.maximum(np.linalg.norm(raw_normals, axis=1, keepdims=True), 1e-15)
    normals[~modified_rows] = base_normals[~modified_rows]
    assert np.array_equal(result[~modified_rows], positions[~modified_rows])
    return positions, base_normals, result, normals, modified_rows, notes


def filtered_baseline(plan, directory, clip, time_s, affected, positions, faces):
    indices = [i for i, value in enumerate(clip['times_s']) if value == time_s]
    if indices:
        key = scan.pose_key(clip, indices[0])
        receipt = scan.receipt_valid(directory, key, plan['identity'], scan.task_for(clip, indices[0]))
        if receipt:
            record = scan.read_json(scan.bundle_paths(directory, key)['contacts'])
            events = {(e['face_a'], e['face_b']): dict(e) for e in record['events']
                      if affected[e['face_a']] or affected[e['face_b']]}
            for e in events.values():
                e['affected_face_a'], e['affected_face_b'] = bool(affected[e['face_a']]), bool(affected[e['face_b']])
            return events, {'method': 'Reused complete full-surface baseline pose; selected changed-knee incident events',
                             'receipt_sha256': scan.digest(scan.bundle_paths(directory, key)['receipt']),
                             'full_baseline_stats': record['stats']}
    events, stats = collision.scan(positions, faces, affected)
    return events, {'method': 'Exact requested baseline pose, changed-knee vs whole-mesh scope', 'stats': stats}


def context(events, positions, rest, faces):
    result = []
    for pair, e in sorted(events.items()):
        a, b = pair
        result.append({**e, 'source_face_a_positions_m': rest[faces[a]].tolist(),
            'source_face_b_positions_m': rest[faces[b]].tolist(),
            'posed_plane_context': scan.signed_plane_context(positions[faces[a]], positions[faces[b]])})
    return result


def main(output, requested_times):
    output = output.resolve()
    if output.exists():
        raise FileExistsError(output)
    output.mkdir(parents=True)
    candidate = ROOT / 'local_rig/character1-slender-body-trial-v06.glb'
    payload = ROOT / 'local_rig/combined_body_trial_v06/rig.json'
    assert scan.digest(candidate) == CANDIDATE_SHA and scan.digest(payload) == RIG_SHA
    model, definitions = GLB(candidate), scan.read_json(payload)
    plan_path = ROOT / 'evidence/rig_v06/dense_body_scan/plan.json'
    plan = scan.verify_plan(plan_path)
    clip = next(c for c in plan['clips'] if c['name'] == 'DeepKneeProbe')
    with np.load(plan_path.parent / 'geometry-basis.npz', allow_pickle=False) as archive:
        basis = {k: archive[k] for k in archive.files}
    faces, rest = basis['faces'], basis['rest']
    source_events = scan.event_map(scan.read_json(scan.bundle_paths(plan_path.parent, 'rest_source')['contacts']))
    records = []
    for ordinal, desired in enumerate(requested_times):
        time_s = min(clip['times_s'], key=lambda t: abs(t - desired))
        if abs(time_s - desired) > 2e-6:
            raise ValueError('Requested time is not a stored/scheduled diagnostic pose')
        began = time.monotonic()
        baseline, baseline_normals, posed, normals, changed, transform_notes = spherical_pose(model, definitions, clip['index'], time_s)
        affected = changed[faces].any(1)
        assert np.isfinite(posed).all() and np.isfinite(normals).all()
        old_events, old_info = filtered_baseline(plan, plan_path.parent, clip, time_s, affected, baseline, faces)
        new_events, stats = collision.scan(posed, faces, affected)
        path = output / f'pose_{ordinal:02d}'
        path.mkdir()
        np.savez_compressed(path / 'virtual_surface.npz', positions=posed, normals=normals,
                            changed_vertex_mask=changed, affected_face_mask=affected)
        scan.atomic_json(path / 'baseline-events.json.gz', {'events': context(old_events, baseline, rest, faces),
                         'provenance': old_info}, compressed=True)
        scan.atomic_json(path / 'proposal-events.json.gz', {'events': context(new_events, posed, rest, faces),
                         'stats': stats}, compressed=True)
        metrics = scan.numeric_observations(posed, normals, basis, plan['ground_y_m'])
        fixed_pairs = [(116024, 129478), (114316, 130569)]
        record = {'clip': clip['name'], 'time_s': time_s, 'candidate_sha256': CANDIDATE_SHA,
            'virtual_surface_sha256': scan.digest(path / 'virtual_surface.npz'),
            'modified_vertex_rows': int(changed.sum()), 'affected_faces_vs_entire_mesh': int(affected.sum()),
            'total_triangles': len(faces), 'unmodified_positions_exact': True,
            'maximum_virtual_position_displacement_m': float(np.linalg.norm(posed - baseline, axis=1).max()),
            'source_changed_region_bounds_m': [model.pos[changed].min(0).tolist(), model.pos[changed].max(0).tolist()] if changed.any() else None,
            'transforms': transform_notes, 'baseline_event_count': len(old_events), 'proposal_event_count': len(new_events),
            'removed_event_pairs': [list(p) for p in sorted(set(old_events) - set(new_events))],
            'added_event_pairs': [list(p) for p in sorted(set(new_events) - set(old_events))],
            'shared_event_extent_changes': [{'faces': list(p),
                'segment_length_change_m': new_events[p]['intersection_length_m'] - old_events[p]['intersection_length_m'],
                'coplanar_area_change_m2': new_events[p]['coplanar_overlap_area_m2'] - old_events[p]['coplanar_overlap_area_m2']}
                for p in sorted(set(old_events) & set(new_events))],
            'proposal_pairs_present_at_source_rest': [list(p) for p in sorted(set(new_events) & set(source_events))],
            'reported_left_witness_pair_retest': [{'faces': list(p), 'baseline_present': p in old_events,
                'proposal_present': p in new_events} for p in fixed_pairs],
            'numeric_observations': metrics, 'elapsed_s': time.monotonic() - began,
            'quality_approval': 'NOT_PROVIDED'}
        scan.atomic_json(path / 'report.json', record)
        records.append(record)
        print(json.dumps({k: record[k] for k in ('time_s', 'affected_faces_vs_entire_mesh', 'baseline_event_count',
                         'proposal_event_count', 'maximum_virtual_position_displacement_m', 'elapsed_s')}), flush=True)
    assert scan.digest(candidate) == CANDIDATE_SHA and scan.digest(payload) == RIG_SHA
    result = {'status': 'VIRTUAL_CAUSAL_CONTROL_ONLY', 'candidate_sha256': CANDIDATE_SHA,
              'authored_rig_sha256': RIG_SHA, 'script_sha256': scan.digest(__file__),
              'scope': 'Specified deep-knee neighborhoods only; changed-knee faces vs complete character',
              'geometry_accessors_weights_clips_unchanged': True, 'candidate_and_payload_bytes_unchanged': True,
              'quality_approval': 'NOT_PROVIDED', 'poses': records,
              'limits': ['Pure spherical skinning is a causal diagnostic, not a four-slot exported implementation.',
                         'Current UpperLeg/LowerLeg pure endpoint rows remain exact; mixed rows use the exact authored source pivot and actual exported rotations.',
                         'Segment length and signed-plane values do not measure penetration depth.',
                         'Full-cycle, transition and visual review is not implied.']}
    scan.atomic_json(output / 'report.json', result)


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--out', type=Path, required=True)
    p.add_argument('--times', type=float, nargs='+', default=[1.4333333333, 1.4666666667, 1.5, 4.4333333333, 4.4666666667, 4.5])
    args = p.parse_args()
    main(args.out, args.times)
