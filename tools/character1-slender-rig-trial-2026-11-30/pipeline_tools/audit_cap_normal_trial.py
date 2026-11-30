#!/usr/bin/env python3
"""Read-only cap-normal scope and moving-orientation audit on a frozen time grid.

This evaluates shading normals against the actual deformed triangle winding.
The dot strata are observations, not a visual-quality acceptance threshold.
"""
from pathlib import Path
import argparse
import copy
import hashlib
import json
import math
import sys

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'pipeline_tools/deps'))
from render_glb import GLB


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def desc(path):
    p = Path(path).resolve()
    return {'path': str(p.relative_to(ROOT)), 'sha256': sha(p)}


def write(path, value):
    Path(path).write_text(json.dumps(value, indent=2, allow_nan=False) + '\n')


def unit(v):
    length = np.linalg.norm(v, axis=-1, keepdims=True)
    if np.any(length == 0) or not np.all(np.isfinite(length)):
        raise ValueError('Undefined finite direction')
    return v / length


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--baseline', type=Path, required=True)
    ap.add_argument('--baseline-sha256', required=True)
    ap.add_argument('--candidate', type=Path, required=True)
    ap.add_argument('--candidate-sha256', required=True)
    ap.add_argument('--plan', type=Path, required=True)
    ap.add_argument('--repair-arrays', type=Path, required=True)
    ap.add_argument('--author-report', type=Path, required=True)
    ap.add_argument('--author-code', type=Path, required=True)
    ap.add_argument('--out', type=Path, required=True)
    ap.add_argument('--static-only', action='store_true',
                    help='Verify exact scope/rest field; do not run the moving time grid.')
    args = ap.parse_args()
    if args.out.exists():
        raise FileExistsError('Use a new audit directory; preserve existing evidence')
    assert sha(args.baseline) == args.baseline_sha256
    assert sha(args.candidate) == args.candidate_sha256
    args.out.mkdir(parents=True)
    inputs = [args.baseline, args.candidate, args.plan, args.repair_arrays,
              args.author_report, args.author_code, Path(__file__),
              ROOT / 'pipeline_tools/deps/render_glb.py']
    before_hashes = [desc(p) for p in inputs]
    old, new = GLB(args.baseline), GLB(args.candidate)
    plan = json.loads(args.plan.read_text())
    author = json.loads(args.author_report.read_text())
    with np.load(args.repair_arrays, allow_pickle=False) as z:
        appended_faces = z['new_faces'].copy()
        cap_ids = len(old.faces) - len(appended_faces) + np.flatnonzero(z['new_face_is_inner_wall'])
    assert np.array_equal(old.faces[-len(appended_faces):], appended_faces)
    caps = old.faces[cap_ids]
    rows = np.unique(caps)
    compact_faces = np.searchsorted(rows, caps)
    capmask = np.zeros(len(old.faces), bool)
    capmask[cap_ids] = True
    outer_rows = np.unique(old.faces[~capmask])
    assert len(caps) == 1271 and len(rows) == 1390
    assert not np.intersect1d(rows, outer_rows).size
    changed = np.flatnonzero(np.any(old.norm != new.norm, axis=1))
    assert np.all(np.isin(changed, rows)) and np.min(changed) >= 100351

    # Undo only the declared container additions; compare the complete document.
    restored = copy.deepcopy(new.j)
    assert len(restored['accessors']) == len(old.j['accessors']) + 1
    assert len(restored['bufferViews']) == len(old.j['bufferViews']) + 1
    added_accessor = restored['accessors'].pop()
    added_view = restored['bufferViews'].pop()
    assert added_accessor == {'bufferView': len(old.j['bufferViews']), 'componentType': 5126,
                              'count': len(old.pos), 'type': 'VEC3'}
    assert added_view == {'buffer': 0, 'byteOffset': len(old.bin),
                         'byteLength': len(old.pos) * 12, 'target': 34962}
    primitive = restored['meshes'][restored['nodes'][new.meshnode]['mesh']]['primitives'][0]
    assert primitive['attributes']['NORMAL'] == len(old.j['accessors'])
    primitive['attributes']['NORMAL'] = old.primitive['attributes']['NORMAL']
    restored['buffers'][0]['byteLength'] = old.j['buffers'][0]['byteLength']
    metadata = restored['extras'].pop('boundedCapNormalTrial')
    if not restored['extras'] and 'extras' not in old.j:
        restored.pop('extras')
    assert restored == old.j
    assert new.bin[:len(old.bin)] == old.bin
    assert len(new.bin) == len(old.bin) + len(old.pos) * 12
    assert new.bin[len(old.bin):] == new.norm.astype('<f4').tobytes()
    exact_arrays = {k: getattr(old, k).dtype == getattr(new, k).dtype and
                    getattr(old, k).tobytes() == getattr(new, k).tobytes()
                    for k in ['pos', 'uv', 'faces', 'joints', 'weights', 'ibm']}
    assert all(exact_arrays.values())
    assert old.norm[:100351].tobytes() == new.norm[:100351].tobytes()
    assert old.norm[outer_rows].tobytes() == new.norm[outer_rows].tobytes()

    # Reconstruct the shortest-arc clamp analytically rather than repeating the
    # author's binary search. Each positive face half-space has a first exit.
    points, weld = np.unique(old.pos, axis=0, return_inverse=True)
    outer_sum = np.zeros((len(points), 3))
    outer_count = np.zeros(len(points), int)
    np.add.at(outer_sum, weld[outer_rows], old.norm[outer_rows])
    np.add.at(outer_count, weld[outer_rows], 1)
    cap_sum = np.zeros_like(outer_sum)
    np.add.at(cap_sum, weld[rows], old.norm[rows])
    nodes = np.unique(weld[rows])
    base = unit(cap_sum[nodes])
    boundary = outer_count[nodes] > 0
    target = np.zeros_like(base)
    target[boundary] = unit(outer_sum[nodes[boundary]])
    t = old.pos[caps].astype(float)
    rest_face_normal = unit(np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]))
    incident = {int(n): [] for n in nodes}
    for fi, face in enumerate(caps):
        for n in np.unique(weld[face]):
            incident[int(n)].append(fi)
    proposal = base.copy()
    fractions = np.zeros(len(nodes))
    exact, clamped = 0, 0
    margin = float(author['minimum_outward_dot_required'])
    for k in np.flatnonzero(boundary):
        face_n = rest_face_normal[incident[int(nodes[k])]]
        d = float(np.clip(base[k] @ target[k], -1, 1))
        angle = math.acos(d)
        if angle < 1e-10 or np.min(face_n @ target[k]) >= margin:
            proposal[k] = target[k]
            fractions[k] = 1
            exact += 1
            continue
        tangent = unit((target[k] - d * base[k])[None])[0]
        aa, bb = face_n @ base[k], face_n @ tangent
        radius = np.hypot(aa, bb)
        exit_angles = np.arctan2(bb, aa) + np.arccos(np.clip((margin + 1e-7) / radius, -1, 1))
        assert np.all(exit_angles > 0)
        stop = min(angle, float(exit_angles.min()))
        proposal[k] = math.cos(stop) * base[k] + math.sin(stop) * tangent
        fractions[k] = stop / angle
        clamped += 1
    expected = proposal[np.searchsorted(nodes, weld[rows])].astype(np.float32)
    reconstruction_error = float(np.max(np.abs(new.norm[rows] - expected)))
    assert reconstruction_error <= 6e-8
    assert exact == 855 and clamped == 426
    assert len(changed) == 1389
    rest_dot_old = np.einsum('fki,fi->fk', unit(old.norm[caps].astype(float)), rest_face_normal)
    rest_dot_new = np.einsum('fki,fi->fk', unit(new.norm[caps].astype(float)), rest_face_normal)
    static = {'status': 'NORMAL_ONLY_SCOPE_VERIFIED_NOT_QUALITY_APPROVAL',
              'inputs': before_hashes, 'cap_face_count': len(caps), 'cap_accessor_rows': len(rows),
              'changed_normal_row_count': len(changed), 'changed_normal_rows': changed.tolist(),
              'noncap_and_original_100351_normals_byte_exact': True,
              'physical_arrays_byte_exact': exact_arrays,
              'complete_document_equal_after_reverting_only_declared_normal_append_and_metadata': True,
              'original_binary_prefix_byte_exact': True,
              'only_appended_payload_is_active_normal_accessor': True,
              'skins_nodes_all_animation_channels_and_image_material_semantics_exact': True,
              'physical_pose_equivalence': 'Position, skin, inverse binds, hierarchy and all animation bytes are exact, so all physical poses are unchanged for every time. No collision rerun is needed for a normal-only change.',
              'clamp_analytic_reconstruction_max_component_error': reconstruction_error,
              'boundary_nodes_exactly_matching_outer_normal': exact,
              'boundary_nodes_clamped': clamped,
              'cap_welded_points': len(nodes), 'cap_boundary_welded_points': int(boundary.sum()),
              'rest_corner_dot_minimum': {'original_planar': float(rest_dot_old.min()), 'new_field': float(rest_dot_new.min())},
              'new_stored_normal_unit_error_max': float(np.max(np.abs(np.linalg.norm(new.norm[rows].astype(float), axis=1) - 1))),
              'declared_metadata': metadata,
              'quality_approval': 'NOT_PROVIDED'}
    write(args.out / 'static-scope.json', static)
    print(json.dumps({'stage': 'static_complete', 'changed_rows': len(changed),
                      'analytic_reconstruction_error': reconstruction_error, 'rest_min_new_dot': float(rest_dot_new.min())}), flush=True)
    if args.static_only:
        assert before_hashes == [desc(p) for p in inputs]
        report = {'status': 'STATIC_SCOPE_COMPLETE_MOVING_NORMAL_SCAN_NOT_RUN',
                  'static_scope': desc(args.out / 'static-scope.json'),
                  'inputs': before_hashes, 'all_inputs_and_code_unchanged': True,
                  'moving_normal_scan': 'Not run; parent paused this unselected appearance trial before the dense loop.',
                  'quality_approval': 'NOT_PROVIDED'}
        write(args.out / 'report.json', report)
        print(json.dumps({'stage': 'static_only_complete', 'report': desc(args.out / 'report.json')}), flush=True)
        return

    bins = np.array([-np.inf, -.5, -.1, -.01, 0., .01, .1, .5, np.inf])
    labels = ['below_-0.5', '[-0.5,-0.1)', '[-0.1,-0.01)', '[-0.01,0)',
              '[0,0.01)', '[0.01,0.1)', '[0.1,0.5)', 'at_least_0.5']
    ncorner = caps.size
    min_old = np.full(ncorner, np.inf)
    min_new = np.full(ncorner, np.inf)
    min_delta = np.full(ncorner, np.inf)
    min_new_pose = np.full(ncorner, -1, int)
    min_delta_pose = np.full(ncorner, -1, int)
    negative_old = np.zeros(ncorner, np.int64)
    negative_new = np.zeros(ncorner, np.int64)
    near_zero_old = np.zeros(ncorner, np.int64)
    near_zero_new = np.zeros(ncorner, np.int64)
    newly_negative = np.zeros(ncorner, np.int64)
    resolved_negative = np.zeros(ncorner, np.int64)
    sample_records, clip_records, checks = [], [], []
    joints, weights = old.joints[rows], old.weights[rows]
    positions = old.pos[rows]
    old_normals, new_normals = old.norm[rows], new.norm[rows]

    def evaluate(ai, time):
        g = old.globals(ai, time)
        matrices = g[old.skin['joints']] @ old.ibm
        blend = np.einsum('vk,vkij->vij', weights, matrices[joints])
        p = np.einsum('vij,vj->vi', blend[:, :3, :3], positions) + blend[:, :3, 3]
        linear = blend[:, :3, :3]
        gram = np.einsum('nji,njk->nik', matrices[:, :3, :3], matrices[:, :3, :3])
        isotropic = np.trace(gram, axis1=1, axis2=2)[:, None, None] / 3 * np.eye(3)
        inverse_transpose = bool(np.max(np.abs(gram - isotropic)) > 1e-5)
        if inverse_transpose:
            linear = np.linalg.inv(linear).transpose(0, 2, 1)
        on = np.einsum('vij,vj->vi', linear, old_normals)
        nn = np.einsum('vij,vj->vi', linear, new_normals)
        ol, nl = np.linalg.norm(on, axis=1), np.linalg.norm(nn, axis=1)
        on /= np.maximum(ol[:, None], 1e-15)
        nn /= np.maximum(nl[:, None], 1e-15)
        tri = p[compact_faces]
        cross = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
        lengths = np.linalg.norm(cross, axis=1)
        assert np.all(lengths > 0)
        face_n = cross / lengths[:, None]
        od = np.einsum('fki,fi->fk', on[compact_faces], face_n)
        nd = np.einsum('fki,fi->fk', nn[compact_faces], face_n)
        assert all(np.all(np.isfinite(a)) for a in [p, on, nn, od, nd, ol, nl])
        return p, on, nn, od, nd, lengths / 2, ol, nl, inverse_transpose

    def witness(k, pose_i):
        f, corner = divmod(int(k), 3)
        rec = sample_records[int(pose_i)]
        p, on, nn, od, nd, area, ol, nl, it = evaluate(rec['animation_index'], rec['time_s'])
        vr = int(caps[f, corner])
        names = [old.j['nodes'][i].get('name', str(i)) for i in old.skin['joints']]
        return {'clip': rec['clip'], 'animation_index': rec['animation_index'],
                'sample_index': rec['sample_index'], 'time_s': rec['time_s'],
                'time_hex': float(rec['time_s']).hex(), 'face_id': int(cap_ids[f]),
                'corner': corner, 'vertex_row': vr, 'face_vertex_rows': caps[f].tolist(),
                'old_corner_dot': float(od[f, corner]), 'new_corner_dot': float(nd[f, corner]),
                'all_old_face_corner_dots': od[f].tolist(), 'all_new_face_corner_dots': nd[f].tolist(),
                'face_area_m2': float(area[f]), 'rest_face_positions_m': old.pos[caps[f]].tolist(),
                'posed_face_positions_m': p[compact_faces[f]].tolist(),
                'old_posed_corner_normal': on[compact_faces[f, corner]].tolist(),
                'new_posed_corner_normal': nn[compact_faces[f, corner]].tolist(),
                'skin': [{'joint': names[int(j)], 'weight': float(w)} for j, w in zip(old.joints[vr], old.weights[vr]) if w > 0]}

    for clip in plan['clips']:
        ai = int(clip['index'])
        assert old.j['animations'][ai]['name'] == clip['name']
        times = np.asarray(clip['times_s'], dtype='<f8')
        assert hashlib.sha256(times.tobytes()).hexdigest() == clip['times_sha256']
        assert len(times) == clip['samples']
        acc_old, acc_new = np.zeros(8, np.int64), np.zeros(8, np.int64)
        start = len(sample_records)
        for si, time in enumerate(times):
            p, on, nn, od, nd, area, ol, nl, it = evaluate(ai, float(time))
            if si in {0, len(times) // 2, len(times) - 1}:
                op, orn = old.pose(ai, float(time))
                np_, nrn = new.pose(ai, float(time))
                errors = {'old_position': float(np.max(np.abs(p - op[rows]))),
                          'new_position': float(np.max(np.abs(p - np_[rows]))),
                          'old_normal': float(np.max(np.abs(on - orn[rows]))),
                          'new_normal': float(np.max(np.abs(nn - nrn[rows]))),
                          'all_vertex_position_change': float(np.max(np.abs(op - np_)))}
                assert max(errors.values()) == 0
                checks.append({'clip': clip['name'], 'time_s': float(time), 'exact_full_pose_reference_errors': errors})
            a, b = od.ravel(), nd.ravel()
            delta = b - a
            pi = len(sample_records)
            lower = b < min_new
            min_new[lower], min_new_pose[lower] = b[lower], pi
            lower = delta < min_delta
            min_delta[lower], min_delta_pose[lower] = delta[lower], pi
            min_old = np.minimum(min_old, a)
            negative_old += a < 0
            negative_new += b < 0
            near_zero_old += np.abs(a) < .01
            near_zero_new += np.abs(b) < .01
            newly_negative += (a >= 0) & (b < 0)
            resolved_negative += (a < 0) & (b >= 0)
            oh, nh = np.histogram(a, bins)[0], np.histogram(b, bins)[0]
            assert oh.sum() == ncorner and nh.sum() == ncorner
            acc_old += oh
            acc_new += nh
            sample_records.append({'clip': clip['name'], 'animation_index': ai, 'sample_index': si,
                'time_s': float(time), 'time_hex': float(time).hex(),
                'old_corner_dot_minimum': float(a.min()), 'new_corner_dot_minimum': float(b.min()),
                'old_dot_strata': oh.tolist(), 'new_dot_strata': nh.tolist(),
                'newly_negative_corners': int(np.count_nonzero((a >= 0) & (b < 0))),
                'resolved_negative_corners': int(np.count_nonzero((a < 0) & (b >= 0))),
                'old_negative_faces': int(np.count_nonzero(np.any(od < 0, axis=1))),
                'new_negative_faces': int(np.count_nonzero(np.any(nd < 0, axis=1))),
                'old_pre_normalization_length_minimum': float(ol.min()),
                'new_pre_normalization_length_minimum': float(nl.min()),
                'old_normal_unit_error_maximum': float(np.max(np.abs(np.linalg.norm(on, axis=1) - 1))),
                'new_normal_unit_error_maximum': float(np.max(np.abs(np.linalg.norm(nn, axis=1) - 1))),
                'minimum_cap_triangle_area_m2': float(area.min()),
                'normal_matrix_inverse_transpose_branch': it})
            if si % 200 == 0:
                print(json.dumps({'stage': 'scan', 'completed': len(sample_records), 'required': plan['required_pose_count'],
                                  'clip': clip['name'], 'time_s': float(time),
                                  'old_min': float(a.min()), 'new_min': float(b.min())}), flush=True)
        cr = {'clip': clip['name'], 'animation_index': ai, 'poses': len(times),
              'time_grid_sha256': clip['times_sha256'],
              'old_dot_strata': acc_old.tolist(), 'new_dot_strata': acc_new.tolist(),
              'old_negative_corner_occurrences': int(acc_old[:4].sum()),
              'new_negative_corner_occurrences': int(acc_new[:4].sum()),
              'old_minimum_dot': min(r['old_corner_dot_minimum'] for r in sample_records[start:]),
              'new_minimum_dot': min(r['new_corner_dot_minimum'] for r in sample_records[start:]),
              'poses_with_new_negative_faces': sum(r['new_negative_faces'] > 0 for r in sample_records[start:]),
              'newly_negative_occurrences': sum(r['newly_negative_corners'] for r in sample_records[start:]),
              'resolved_negative_occurrences': sum(r['resolved_negative_corners'] for r in sample_records[start:])}
        clip_records.append(cr)
        print(json.dumps({'stage': 'clip_complete', **cr}), flush=True)
    assert len(sample_records) == plan['required_pose_count'] == 4239
    selected = np.argsort(min_new)[:24]
    negative_selected = np.flatnonzero(newly_negative)
    negative_selected = negative_selected[np.argsort(min_new[negative_selected])[:24]]
    witnesses = {'lowest_distinct_corner_dots': [witness(k, min_new_pose[k]) for k in selected],
                 'newly_negative_corners_worst_overall_state': [witness(k, min_new_pose[k]) for k in negative_selected],
                 'largest_negative_dot_changes': [witness(k, min_delta_pose[k]) for k in np.argsort(min_delta)[:16]]}
    np.savez_compressed(args.out / 'per-corner-observations.npz', cap_face_ids=cap_ids, cap_vertex_rows=caps,
                        minimum_old_dot=min_old.reshape(-1, 3), minimum_new_dot=min_new.reshape(-1, 3),
                        minimum_new_pose=min_new_pose.reshape(-1, 3), minimum_dot_delta=min_delta.reshape(-1, 3),
                        minimum_dot_delta_pose=min_delta_pose.reshape(-1, 3),
                        old_negative_occurrences=negative_old.reshape(-1, 3), new_negative_occurrences=negative_new.reshape(-1, 3),
                        old_abs_dot_below_0_01_occurrences=near_zero_old.reshape(-1, 3),
                        new_abs_dot_below_0_01_occurrences=near_zero_new.reshape(-1, 3),
                        newly_negative_occurrences=newly_negative.reshape(-1, 3),
                        resolved_negative_occurrences=resolved_negative.reshape(-1, 3))
    write(args.out / 'per-pose-observations.json', {'dot_strata': labels, 'poses': sample_records})
    write(args.out / 'worst-witnesses.json', witnesses)
    assert before_hashes == [desc(p) for p in inputs]
    summary = {'status': 'DENSE_NORMAL_ORIENTATION_OBSERVATIONS_COMPLETE_NOT_QUALITY_APPROVAL',
               'inputs': before_hashes, 'static_scope': desc(args.out / 'static-scope.json'),
               'frozen_plan_pose_count': plan['required_pose_count'], 'completed_pose_count': len(sample_records),
               'cap_faces_per_pose': len(caps), 'cap_corners_per_pose': ncorner,
               'total_compared_face_corner_samples': ncorner * len(sample_records),
               'dot_strata': labels, 'clips': clip_records,
               'old_negative_corner_occurrences': int(negative_old.sum()),
               'new_negative_corner_occurrences': int(negative_new.sum()),
               'newly_negative_corner_occurrences': int(newly_negative.sum()),
               'resolved_negative_corner_occurrences': int(resolved_negative.sum()),
               'old_distinct_negative_corners': int(np.count_nonzero(negative_old)),
               'new_distinct_negative_corners': int(np.count_nonzero(negative_new)),
               'old_near_zero_absolute_dot_below_0_01_occurrences': int(near_zero_old.sum()),
               'new_near_zero_absolute_dot_below_0_01_occurrences': int(near_zero_new.sum()),
               'old_minimum_dot': float(min_old.min()), 'new_minimum_dot': float(min_new.min()),
               'all_cap_positions_normals_and_dots_finite': True,
               'undefined_geometric_face_normals': 0,
               'old_pre_normalization_length_minimum': min(r['old_pre_normalization_length_minimum'] for r in sample_records),
               'new_pre_normalization_length_minimum': min(r['new_pre_normalization_length_minimum'] for r in sample_records),
               'old_normal_unit_error_maximum': max(r['old_normal_unit_error_maximum'] for r in sample_records),
               'new_normal_unit_error_maximum': max(r['new_normal_unit_error_maximum'] for r in sample_records),
               'minimum_cap_triangle_area_m2': min(r['minimum_cap_triangle_area_m2'] for r in sample_records),
               'subset_evaluator_exact_full_pose_checks': checks,
               'all_inputs_and_code_unchanged': True,
               'outputs': [desc(args.out / n) for n in ['per-pose-observations.json', 'per-corner-observations.npz', 'worst-witnesses.json']],
               'limits': ['A negative dot means the skinned shading normal points opposite that actual triangle winding. It is not a collision or automatic visible-quality verdict.',
                          'Near-zero and severity strata are descriptive; no quality acceptance tolerance was altered.',
                          'Orientation uses the pinned GLB evaluator normal convention. Native PBR appearance remains a separately reviewed result.',
                          'Only the declared added cap faces/rows are evaluated dynamically; physical semantics and all other normals are byte-exact.',
                          'No model, source, frozen input or author implementation was edited.'],
               'quality_approval': 'NOT_PROVIDED'}
    write(args.out / 'report.json', summary)
    print(json.dumps({'stage': 'complete', 'report': desc(args.out / 'report.json'),
                      'old_negative': int(negative_old.sum()), 'new_negative': int(negative_new.sum()),
                      'old_min': float(min_old.min()), 'new_min': float(min_new.min())}), flush=True)


if __name__ == '__main__':
    main()
