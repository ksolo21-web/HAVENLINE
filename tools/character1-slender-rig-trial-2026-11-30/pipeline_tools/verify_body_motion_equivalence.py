#!/usr/bin/env python3
"""Read-only, named-joint body equivalence proof between two frozen GLBs.

The proof excludes the explicit hand-overlay rows. It does not transfer hand,
whole-mesh contact, material-renderer, transition, or character approval.
"""
import os
for _name in ('OMP_NUM_THREADS', 'OPENBLAS_NUM_THREADS', 'MKL_NUM_THREADS', 'NUMEXPR_NUM_THREADS'):
    os.environ[_name] = '1'

import argparse
import hashlib
import json
from pathlib import Path
import sys
import time

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE / 'deps'))
from render_glb import GLB


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def arrsha(value):
    return hashlib.sha256(np.ascontiguousarray(value).tobytes()).hexdigest()


def names(model):
    output = [node.get('name', f'unnamed-node-{i}') for i, node in enumerate(model.j['nodes'])]
    assert len(output) == len(set(output)), 'Ambiguous node names'
    return output


def channels(model, index, node_names):
    result = {}
    for channel in model.j['animations'][index]['channels']:
        target = channel['target']
        key = (node_names[target['node']], target['path'])
        assert key not in result
        sampler = model.j['animations'][index]['samplers'][channel['sampler']]
        result[key] = (sampler.get('interpolation', 'LINEAR'),
                       model.acc(sampler['input']), model.acc(sampler['output']))
    return result


def local_definition(node):
    return {name: node.get(name, default) for name, default in (
        ('translation', [0, 0, 0]), ('rotation', [0, 0, 0, 1]),
        ('scale', [1, 1, 1]), ('matrix', None))}


def subset_pose(model, matrices, selected):
    blended = np.einsum('vk,vkij->vij', model.weights[selected], matrices[model.joints[selected]])
    positions = np.einsum('vij,vj->vi', blended[:, :3, :3], model.pos[selected]) + blended[:, :3, 3]
    # Every influencing skin matrix is a rigid transform in this proof.
    normals = np.einsum('vij,vj->vi', blended[:, :3, :3], model.norm[selected])
    normals /= np.maximum(np.linalg.norm(normals, axis=1, keepdims=True), 1e-15)
    return positions, normals


def main(args):
    started = time.monotonic()
    paths = [args.before, args.after, args.overlay, args.plan, Path(__file__), HERE / 'deps/render_glb.py']
    input_hashes = {str(p.resolve()): sha(p) for p in paths}
    before, after = GLB(args.before), GLB(args.after)
    plan = json.loads(args.plan.read_text())
    assert sha(args.after) == plan['candidate']['sha256']
    mask_data = np.load(args.overlay, allow_pickle=False)
    mask = mask_data['accessor_row_mask'].astype(bool)
    assert mask.shape == (len(before.pos),)
    assert np.array_equal(mask_data['selected_rows'], np.flatnonzero(mask))
    assert np.array_equal(mask_data['selected_positions'], after.pos[mask])
    assert all(np.array_equal(getattr(before, field), getattr(after, field))
               for field in ('pos', 'norm', 'uv', 'faces'))
    a_names, b_names = names(before), names(after)
    a_index, b_index = {n:i for i,n in enumerate(a_names)}, {n:i for i,n in enumerate(b_names)}
    a_skin_names = [a_names[n] for n in before.skin['joints']]
    b_skin_names = [b_names[n] for n in after.skin['joints']]
    b_skin_index = {n:i for i,n in enumerate(b_skin_names)}
    a_to_b = np.asarray([b_skin_index[name] for name in a_skin_names])
    body = ~mask
    assert np.array_equal(before.weights[body], after.weights[body]), 'Body packed weights changed'
    active = before.weights[body] != 0
    assert np.array_equal(a_to_b[before.joints[body]][active], after.joints[body][active]), 'Body joint identities changed'
    used_joint_indices = np.unique(before.joints[body][active])
    used = {a_skin_names[i] for i in used_joint_indices}
    a_parents = {c:i for i,node in enumerate(before.j['nodes']) for c in node.get('children', [])}
    b_parents = {c:i for i,node in enumerate(after.j['nodes']) for c in node.get('children', [])}
    closure = set(used)
    for name in list(used):
        index = a_index[name]
        while index in a_parents:
            index = a_parents[index]
            closure.add(a_names[index])
    for name in closure:
        ai, bi = a_index[name], b_index[name]
        assert local_definition(before.j['nodes'][ai]) == local_definition(after.j['nodes'][bi]), name
        ap = a_names[a_parents[ai]] if ai in a_parents else None
        bp = b_names[b_parents[bi]] if bi in b_parents else None
        assert ap == bp, name
    assert np.array_equal(before.ibm[used_joint_indices], after.ibm[a_to_b[used_joint_indices]])
    a_animations = {a['name']:i for i,a in enumerate(before.j['animations'])}
    b_animations = {a['name']:i for i,a in enumerate(after.j['animations'])}
    referenced = np.zeros(len(body), dtype=bool)
    referenced[after.faces.reshape(-1)] = True
    selected = np.flatnonzero(body & referenced)
    face_scope = body[after.faces].all(axis=1)
    clip_records = []
    for clip in plan['clips']:
        name = clip['name']
        if name not in args.clips:
            continue
        ai, bi = a_animations[name], b_animations[name]
        ac, bc = channels(before, ai, a_names), channels(after, bi, b_names)
        keys = {k for k in ac if k[0] in closure} | {k for k in bc if k[0] in closure}
        for key in sorted(keys):
            assert key in ac and key in bc, key
            assert ac[key][0] == bc[key][0] == 'LINEAR', key
            assert np.array_equal(ac[key][1], bc[key][1]), (name, key, 'times')
            assert np.array_equal(ac[key][2], bc[key][2]), (name, key, 'values')
        times = np.asarray(clip['times_s'], dtype=np.float64)
        max_matrix = max_position = max_normal = 0.
        matrix_exact = position_exact = normal_exact = True
        # Dense joint matrix comparison is cheap and, with the exact skin rows,
        # establishes exact evaluator output without redundant dense PN files.
        # Nine full-body poses additionally exercise the actual skin sum.
        spatial_samples = set(np.linspace(0, len(times) - 1, 9).round().astype(int))
        for sample, stamp in enumerate(times):
            am = before.globals(ai, float(stamp))[before.skin['joints']] @ before.ibm
            bm = after.globals(bi, float(stamp))[after.skin['joints']] @ after.ibm
            lhs, rhs = am[used_joint_indices], bm[a_to_b[used_joint_indices]]
            matrix_exact &= np.array_equal(lhs, rhs)
            max_matrix = max(max_matrix, float(np.abs(lhs - rhs).max()))
            gram = np.einsum('nji,njk->nik', lhs[:, :3, :3], lhs[:, :3, :3])
            assert float(np.abs(gram - np.eye(3)).max()) < 1e-5
            if sample in spatial_samples:
                ap, an = subset_pose(before, am, selected)
                bp, bn = subset_pose(after, bm, selected)
                position_exact &= np.array_equal(ap, bp)
                normal_exact &= np.array_equal(an, bn)
                max_position = max(max_position, float(np.linalg.norm(ap - bp, axis=1).max()))
                max_normal = max(max_normal, float(np.linalg.norm(an - bn, axis=1).max()))
        assert matrix_exact and position_exact and normal_exact
        record = {'name': name, 'channels_in_body_ancestor_closure': len(keys),
                  'rest_hierarchy_and_all_channel_values_exact': True,
                  'all_time_equivalence_from_identical_linear_TRS_inputs': True,
                  'dense_skin_matrix_samples': len(times),
                  'all_stored_keys_in_dense_grid': clip['all_stored_key_times_present'],
                  'maximum_sample_interval_s': clip['maximum_sample_interval_s'],
                  'dense_body_skin_matrices_exact': bool(matrix_exact),
                  'maximum_skin_matrix_difference': max_matrix,
                  'full_body_spatial_checks': len(spatial_samples),
                  'spatial_times_s': [float(times[i]) for i in sorted(spatial_samples)],
                  'spatial_positions_exact': bool(position_exact), 'spatial_normals_exact': bool(normal_exact),
                  'maximum_position_difference_m': max_position, 'maximum_normal_difference': max_normal}
        clip_records.append(record)
        print(json.dumps({'clip': name, 'matrix_samples': len(times), 'max_position_difference_m': max_position}), flush=True)
    assert set(args.clips) == {c['name'] for c in clip_records}
    assert all(sha(p) == h for p,h in input_hashes.items()), 'Inputs changed during proof'
    report = {'status': 'EXACT_BODY_MOTION_EQUIVALENCE_WITH_EXPLICIT_HAND_EXCLUSION',
              'before_sha256': sha(args.before), 'after_sha256': sha(args.after),
              'overlay_sha256': sha(args.overlay), 'input_sha256': input_hashes,
              'geometry_arrays_exact': True, 'body_packed_weights_and_named_joint_columns_exact': True,
              'body_inverse_bind_matrices_exact': True, 'body_ancestor_names': sorted(closure),
              'body_influencing_joint_names': sorted(used),
              'excluded_hand_accessor_rows': int(mask.sum()), 'all_body_accessor_rows': int(body.sum()),
              'referenced_body_accessor_rows': len(selected), 'whole_body_triangles': int(face_scope.sum()),
              'triangles_touching_excluded_hand_rows': int((~face_scope).sum()),
              'body_scope_mask_sha256': arrsha(body), 'clips': clip_records,
              'interpretation': 'Every body-only triangle has identical positions and normals for these clips. Body-only deformation, foot and cloth witnesses can be transferred by matching face IDs/times. Whole-mesh interactions with changed hand rows cannot be transferred.',
              'limits': ['No hand-motion or hand-to-body contact equivalence claim.',
                         'No material/renderer or transition claim from this proof alone.',
                         'No inherited whole-character quality approval; v07 dense all-triangle scan and current-hash reviews remain required.'],
              'quality_approval': 'NOT_PROVIDED', 'inputs_unchanged': True,
              'elapsed_s': time.monotonic() - started}
    args.out.parent.mkdir(parents=True, exist_ok=True)
    if args.out.exists():
        raise FileExistsError(args.out)
    args.out.write_text(json.dumps(report, indent=2, allow_nan=False) + '\n')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('before', type=Path)
    parser.add_argument('after', type=Path)
    parser.add_argument('--overlay', type=Path, required=True)
    parser.add_argument('--plan', type=Path, required=True)
    parser.add_argument('--out', type=Path, required=True)
    parser.add_argument('--clips', nargs='+', default=['Walk', 'WalkForward', 'Run', 'RunForward', 'DeepKneeProbe'])
    main(parser.parse_args())
