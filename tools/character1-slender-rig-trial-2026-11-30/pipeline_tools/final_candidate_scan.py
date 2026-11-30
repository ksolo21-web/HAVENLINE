#!/usr/bin/env python3
"""Read-only, resumable exported-GLB surface observations; never a quality verdict.

prepare binds exact files and creates a complete >=120 Hz/key-time schedule.
run evaluates every triangle against the whole mesh through the unchanged
float64 triangle_collision narrowphase. No source contacts are discarded.
"""
from __future__ import annotations

import os
# Set before NumPy/SciPy imports, also in each spawned worker. The external
# process count is bounded separately; BLAS must not multiply that count.
for _key in ('OMP_NUM_THREADS', 'OPENBLAS_NUM_THREADS', 'MKL_NUM_THREADS',
             'VECLIB_MAXIMUM_THREADS', 'NUMEXPR_NUM_THREADS'):
    os.environ[_key] = '1'

import argparse
from collections import Counter
from concurrent.futures import ProcessPoolExecutor, wait, FIRST_COMPLETED
from contextlib import contextmanager
from datetime import datetime, timezone
import fcntl
import gzip
import hashlib
import json
import math
import multiprocessing
from pathlib import Path
import sys
import time
import traceback

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import triangle_collision as collision
from offline_skin_scan import GLB, coincident_pairs, report_fingers

SCHEMA = 'whole-export-surface-observations-v1'
STATE = {}


def digest(path):
    h = hashlib.sha256()
    with Path(path).open('rb') as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b''):
            h.update(block)
    return h.hexdigest()


def encoded(value):
    return json.dumps(value, sort_keys=True, separators=(',', ':'),
                      ensure_ascii=False, allow_nan=False).encode()


def array_digest(value):
    return hashlib.sha256(np.ascontiguousarray(value).tobytes()).hexdigest()


def utc():
    return datetime.now(timezone.utc).isoformat()


def atomic_bytes(path, data):
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_name(path.name + f'.{os.getpid()}.tmp')
    with temporary.open('wb') as stream:
        stream.write(data)
        stream.flush()
        os.fsync(stream.fileno())
    temporary.replace(path)


def atomic_json(path, value, compressed=False):
    data = encoded(value) + b'\n'
    atomic_bytes(path, gzip.compress(data, compresslevel=5, mtime=0) if compressed else data)


def read_json(path):
    path = Path(path)
    data = path.read_bytes()
    return json.loads(gzip.decompress(data) if path.suffix == '.gz' else data)


def descriptor(path, expected=None):
    path = Path(path).resolve()
    actual = digest(path)
    if expected is not None and actual != expected:
        raise ValueError(f'Input fingerprint mismatch: {path}')
    return {'path': str(path), 'sha256': actual, 'bytes': path.stat().st_size}


def code_descriptors():
    paths = [Path(__file__).resolve(), HERE / 'offline_skin_scan.py',
             HERE / 'triangle_collision.py', HERE / 'conservative_aabb.py',
             HERE / 'conservative_aabb.cpp', HERE / 'deps/render_glb.py']
    return {str(p.relative_to(HERE)): descriptor(p) for p in paths}


def verify_descriptors(items):
    for item in items:
        if digest(item['path']) != item['sha256']:
            raise ValueError('Frozen input or evaluator changed: ' + item['path'])


def complete_time_grid(key_times, rate):
    """Retain every exact key, filling each gap instead of merging keys away."""
    if not math.isfinite(rate) or rate < 120:
        raise ValueError('Sampling rate must be finite and at least 120 Hz')
    keys = np.unique(np.asarray(key_times, dtype=np.float64))
    if not len(keys) or not np.isfinite(keys).all() or keys[0] < 0:
        raise ValueError('Animation keys must be finite, nonnegative, nonempty')
    anchors = np.unique(np.r_[0., keys])
    parts = []
    for a, b in zip(anchors[:-1], anchors[1:]):
        divisions = max(1, int(math.ceil(float(b - a) * rate)))
        parts.append(np.linspace(a, b, divisions + 1, dtype=np.float64)[:-1])
    times = np.r_[np.concatenate(parts) if parts else np.empty(0), anchors[-1]]
    if not np.isin(keys, times).all():
        raise AssertionError('A stored key was omitted from the scan grid')
    gaps = np.diff(times)
    if len(gaps) and (np.any(gaps <= 0) or gaps.max() > 1. / rate + 2e-14):
        raise AssertionError('Invalid time grid')
    return times


def schedule(model, rate):
    result = []
    for ai, animation in enumerate(model.j.get('animations', [])):
        keys, sampler_notes = [], []
        if not animation.get('samplers') or not animation.get('channels'):
            raise ValueError(f'Animation {ai} has no usable samplers/channels')
        # The verified helper's STEP endpoint behavior is not used silently.
        # Current authored exports use LINEAR channels. Unsupported exports
        # block preparation rather than produce a partial all-clips claim.
        for si, sampler in enumerate(animation['samplers']):
            interpolation = sampler.get('interpolation', 'LINEAR')
            if interpolation != 'LINEAR':
                raise ValueError(f'Coverage gap: clip {ai}, sampler {si} uses {interpolation}; this driver binds the verified LINEAR evaluator only')
            ts = model.acc(sampler['input'])[:, 0].astype(np.float64)
            values = model.acc(sampler['output'])
            if not len(ts) or not np.isfinite(ts).all() or np.any(np.diff(ts) <= 0):
                raise ValueError(f'Invalid key times in clip {ai}, sampler {si}')
            if len(values) != len(ts) or not np.isfinite(values).all():
                raise ValueError(f'Invalid key values in clip {ai}, sampler {si}')
            keys.extend(ts.tolist())
            sampler_notes.append({'sampler': si, 'keys': len(ts),
                                  'times_sha256': array_digest(ts),
                                  'values_sha256': array_digest(values)})
        targets = [(ch['target']['node'], ch['target']['path']) for ch in animation['channels']]
        if len(targets) != len(set(targets)):
            raise ValueError(f'Duplicate animation target channels in clip {ai}')
        if any('matrix' in model.j['nodes'][node] for node, _ in targets):
            raise ValueError(f'Coverage gap: animated matrix node in clip {ai}')
        times = complete_time_grid(keys, rate)
        gaps = np.diff(times)
        result.append({'index': ai, 'name': animation.get('name', str(ai)),
                       'times_s': times.tolist(), 'times_sha256': array_digest(times),
                       'samples': len(times), 'stored_key_time_count': len(np.unique(keys)),
                       'all_stored_key_times_present': True, 'start_s': 0.,
                       'end_s': float(times[-1]),
                       'maximum_sample_interval_s': float(gaps.max()) if len(gaps) else 0.,
                       'minimum_sample_interval_s': float(gaps.min()) if len(gaps) else None,
                       'nominal_minimum_hz': rate, 'floating_time_tolerance_s': 2e-14,
                       'samplers': sampler_notes})
    if not result:
        raise ValueError('Candidate has no exported animation clips')
    return result


def root_anchor(model, requested):
    if requested is not None:
        matches = [i for i, node in enumerate(model.j['nodes']) if node.get('name') == requested]
        if len(matches) != 1:
            raise ValueError('Requested root anchor is absent or ambiguous: ' + requested)
        return {'node': matches[0], 'name': requested, 'selection': 'explicit'}
    if 'skeleton' in model.skin:
        node = model.skin['skeleton']
        return {'node': node, 'name': model.j['nodes'][node].get('name'), 'selection': 'skin.skeleton'}
    parents = {child: i for i, node in enumerate(model.j['nodes']) for child in node.get('children', [])}
    chains = []
    for node in model.skin['joints']:
        chain = [node]
        while node in parents:
            node = parents[node]
            if node in chain:
                raise ValueError('Cyclic node hierarchy')
            chain.append(node)
        chains.append(chain[::-1])
    common = None
    for values in zip(*chains):
        if len(set(values)) != 1:
            break
        common = values[0]
    return None if common is None else {'node': common,
        'name': model.j['nodes'][common].get('name'), 'selection': 'joint lowest common ancestor'}


def prepare(source, candidate, output, source_hash, candidate_hash, rate=120.,
            ground_y=None, semantics=None, semantics_hash=None, face_map=None,
            face_map_hash=None, requested_root=None, pair_batch=50000, selected_clips=None):
    source_info, candidate_info = descriptor(source, source_hash), descriptor(candidate, candidate_hash)
    if source_info['path'] == candidate_info['path']:
        raise ValueError('Source and candidate must be separate files')
    if pair_batch < 1:
        raise ValueError('Narrowphase pair batch must be positive')
    source_model, model = GLB(source_info['path']), GLB(candidate_info['path'])
    if source_model.skin or source_model.j.get('animations'):
        raise ValueError('Source-rest attribution requires the unskinned repaired source')
    if not model.skin:
        raise ValueError('Candidate has no skin')
    for key in ('pos', 'norm', 'uv', 'faces'):
        if not np.array_equal(getattr(source_model, key), getattr(model, key)):
            raise ValueError('Source geometry/order differs at ' + key)
        if not np.isfinite(getattr(model, key)).all():
            raise ValueError('Nonfinite source attribute: ' + key)
    faces = model.faces.astype(np.int64)
    if not len(faces) or faces.min() < 0 or faces.max() >= len(model.pos):
        raise ValueError('Invalid triangle indices')
    if model.joints.shape != (len(model.pos), 4) or model.weights.shape != model.joints.shape:
        raise ValueError('Exactly four stored skin slots per row are required')
    if (not np.isfinite(model.weights).all() or np.any(model.weights < 0) or
        model.joints.min() < 0 or model.joints.max() >= len(model.skin['joints'])):
        raise ValueError('Invalid skin weights or joint indices')
    if model.ibm.shape != (len(model.skin['joints']), 4, 4) or not np.isfinite(model.ibm).all():
        raise ValueError('Invalid inverse bind matrices')
    sums = model.weights.astype(np.float64).sum(1)
    if np.max(np.abs(sums - 1)) > 2e-6:
        raise ValueError('Skin weight sum exceeds the supported numerical contract')
    all_clips = schedule(model, rate)
    if selected_clips:
        if len(selected_clips) != len(set(selected_clips)):
            raise ValueError('Selected clip names must be unique')
        for name in selected_clips:
            if sum(c['name'] == name for c in all_clips) != 1:
                raise ValueError('Selected clip is absent or ambiguous: ' + name)
        clips = [c for c in all_clips if c['name'] in selected_clips]
    else:
        clips = all_clips
    omitted_clips = [{'index': c['index'], 'name': c['name'], 'status': 'UNTESTED_OUTSIDE_EXPLICIT_SCOPE'}
                     for c in all_clips if c not in clips]
    rest, rest_normals = source_model.pose()
    bound, bound_normals = model.pose()
    if not all(np.isfinite(a).all() for a in (rest, rest_normals, bound, bound_normals)):
        raise ValueError('Nonfinite rest pose')
    referenced = np.unique(faces)
    pairs, group_count = coincident_pairs(source_model.pos[referenced])
    pairs = referenced[pairs]
    edges = np.unique(np.sort(np.concatenate([faces[:, [0, 1]], faces[:, [1, 2]],
                                             faces[:, [2, 0]]]), axis=1), axis=0)
    lengths = np.linalg.norm(rest[edges[:, 1]] - rest[edges[:, 0]], axis=1)
    original_face_ids = np.full(len(faces), -2, dtype=np.int64)
    extra_inputs = []
    face_map_info = None
    if face_map:
        face_map_info = descriptor(face_map, face_map_hash)
        extra_inputs.append(face_map_info)
        with np.load(face_map_info['path'], allow_pickle=False) as data:
            retained = data['retained_source_face_ids'].astype(np.int64)
        if retained.ndim != 1 or len(retained) > len(faces) or np.any(retained < 0) or len(np.unique(retained)) != len(retained):
            raise ValueError('Invalid supplied repair face map')
        original_face_ids[:len(retained)] = retained
        original_face_ids[len(retained):] = -1
    semantic_data, semantic_info = None, None
    if semantics:
        semantic_info = descriptor(semantics, semantics_hash)
        extra_inputs.append(semantic_info)
        semantic_data = read_json(semantic_info['path'])
    floor = float(rest[referenced, 1].min() if ground_y is None else ground_y)
    if not math.isfinite(floor):
        raise ValueError('Ground plane must be finite')
    skin_bind = model.globals()[model.skin['joints']] @ model.ibm
    bind_error = np.linalg.norm(bound - rest, axis=1)
    totals = np.bincount(model.joints[referenced].reshape(-1),
                         weights=model.weights[referenced].reshape(-1), minlength=len(model.skin['joints']))
    structural = {'source_geometry_order_and_attributes_exact': True,
        'vertex_rows': len(rest), 'referenced_rows': len(referenced),
        'unreferenced_rows_excluded_from_surface_metrics': int(len(rest) - len(referenced)),
        'triangle_count': len(faces), 'unique_index_edge_count': len(edges),
        'joint_count': len(model.skin['joints']), 'stored_skin_slots': 4,
        'maximum_weight_sum_error': float(np.max(np.abs(sums - 1))),
        'minimum_weight': float(model.weights.min()),
        'rest_world_displacement_max_m': float(bind_error[referenced].max()),
        'rest_world_displacement_rms_m': float(np.sqrt(np.mean(bind_error[referenced] ** 2))),
        'all_accessor_rest_world_displacement_max_m': float(bind_error.max()),
        'maximum_joint_bind_matrix_identity_residual': float(np.max(np.abs(skin_bind - np.eye(4)))),
        'exact_source_coincident_groups': group_count, 'exact_source_coincident_pairs': len(pairs),
        'source_zero_or_near_zero_edges_count': int((lengths <= 1e-8).sum()),
        'source_submillimetre_edges_count': int(((lengths > 1e-8) & (lengths < .001)).sum()),
        'source_edges_at_least_one_mm_count': int((lengths >= .001).sum()),
        'joint_weight_totals': [{'name': model.j['nodes'][node].get('name'), 'node': int(node),
                                'sum': float(totals[i])} for i, node in enumerate(model.skin['joints'])],
        'fingers': report_fingers(model, semantic_data, referenced)}
    plan = {'schema': SCHEMA, 'source': source_info, 'candidate': candidate_info,
        'extra_inputs': extra_inputs, 'face_map': face_map_info, 'semantics': semantic_info,
        'algorithms': code_descriptors(), 'clips': clips, 'required_pose_count': sum(c['samples'] for c in clips),
        'rate_hz': float(rate), 'ground_y_m': floor, 'root_anchor': root_anchor(model, requested_root),
        'narrowphase_pair_batch': int(pair_batch), 'collision_eps_m': collision.EPS,
        'collision_barycentric_eps': collision.BARY_EPS, 'scope': 'Every exported triangle against every triangle; all clips and every key time',
        'clip_scope': 'EXPLICIT_SUBSET' if omitted_clips else 'ALL_EXPORTED_CLIPS',
        'omitted_clips': omitted_clips,
        'source_reference': 'Unanimated, unskinned repaired source at rest; this is not an approved animated-motion baseline',
        'quality_approval': 'NOT_PROVIDED',
        'limits': ['Discrete samples cannot prove absence between samples.',
            'Degenerate proposed triangle pairs are recorded as unclassified.',
            'Near-coplanar tests use the unchanged 1e-8 m core tolerance.',
            'Intersection segment length and signed plane context are not penetration depth.',
            'Existing source pair identity does not classify a contact as harmless.',
            'Ground and loop observations do not infer stance intent or clip loop intent.',
            'This scan does not review PBR appearance, functional anatomy, transition mixers, or runtime integration.',
            'Four-slot LINEAR TRS export support only; unsupported animation representations block preparation.']}
    if omitted_clips:
        plan['scope'] = 'Every exported triangle against every triangle; every key time in the explicitly selected clips only'
        plan['limits'].append('Explicitly omitted exported clips remain untested; subset completion is not whole-export coverage.')
    plan['identity'] = hashlib.sha256(encoded(plan)).hexdigest()
    output = Path(output).resolve()
    if (output / 'plan.json').exists():
        if read_json(output / 'plan.json')['identity'] != plan['identity']:
            raise ValueError('Resume directory belongs to different inputs/settings/evaluator')
        return output / 'plan.json'
    if output.exists() and any(output.iterdir()):
        raise ValueError('New scan output directory must be empty')
    output.mkdir(parents=True, exist_ok=True)
    # NumPy writes to a private temporary stream, then the complete file moves.
    temporary = output / f'geometry-basis.{os.getpid()}.tmp'
    with temporary.open('wb') as stream:
        np.savez_compressed(stream, rest=rest, faces=faces, referenced=referenced,
                            seam_pairs=pairs, edges=edges, rest_lengths=lengths,
                            original_face_ids=original_face_ids)
    temporary.replace(output / 'geometry-basis.npz')
    atomic_json(output / 'structure.json', structural)
    # Generated basis files are bound by an outer file receipt; plan identity
    # stays independent of compression/container metadata.
    atomic_json(output / 'basis-receipt.json', {'identity': plan['identity'],
        'files': {name: digest(output / name) for name in ('geometry-basis.npz', 'structure.json')}})
    atomic_json(output / 'plan.json', plan)
    verify_descriptors([source_info, candidate_info, *extra_inputs])
    return output / 'plan.json'


def verify_plan(path):
    path = Path(path).resolve()
    plan = read_json(path)
    identity = plan.pop('identity')
    if identity != hashlib.sha256(encoded(plan)).hexdigest():
        raise ValueError('Scan plan identity is invalid')
    plan['identity'] = identity
    verify_descriptors([plan['source'], plan['candidate'], *plan['extra_inputs'], *plan['algorithms'].values()])
    basis = read_json(path.parent / 'basis-receipt.json')
    if basis['identity'] != identity:
        raise ValueError('Geometry basis belongs to another run')
    for name, expected in basis['files'].items():
        if digest(path.parent / name) != expected:
            raise ValueError('Generated frozen basis changed: ' + name)
    return plan


def whole_surface_scan(positions, faces, pair_batch):
    """Same verified core, batched only to bound temporary memory per worker."""
    positions = np.asarray(positions, dtype=np.float64)
    if not np.isfinite(positions).all():
        raise ValueError('Nonfinite collision surface')
    affected = np.ones(len(faces), dtype=bool)
    pairs = collision.conservative_aabb.proposals(positions, faces, affected, eps=collision.EPS)
    events, stats = {}, Counter()
    for start in range(0, len(pairs), pair_batch):
        found, observations = collision.narrow(positions, faces, pairs[start:start + pair_batch], affected)
        events.update(found)
        stats.update(observations)
    stats = dict(stats)
    for key in ('broadphase_pairs', 'shared_edge_only', 'shared_point_or_edge_only',
                'coplanar_pairs_tested', 'degenerate_pairs_unclassified', 'actual_events'):
        stats.setdefault(key, 0)
    stats.update(broadphase='conservative_float64_AABB_BVH',
                 all_triangle_scope=True, triangle_count=len(faces),
                 narrowphase_pair_batch=pair_batch, actual_events=len(events))
    return events, stats


def event_map(record):
    return {(e['face_a'], e['face_b']): e for e in record['events']}


def bundle_paths(output, key):
    base = Path(output) / 'poses' / key
    return {kind: base.with_suffix(extension) for kind, extension in (
        ('contacts', '.contacts.json.gz'), ('attribution', '.attribution.json.gz'),
        ('observations', '.observations.json'), ('receipt', '.receipt.json'))}


def receipt_valid(output, key, identity, expected_task=None):
    paths = bundle_paths(output, key)
    if not paths['receipt'].exists():
        return None
    record = read_json(paths['receipt'])
    if record.get('identity') != identity or (expected_task is not None and record.get('task') != expected_task):
        raise ValueError('Pose receipt identity/task mismatch: ' + key)
    for kind in ('contacts', 'attribution', 'observations'):
        if not paths[kind].exists() or digest(paths[kind]) != record['files'][kind]:
            raise ValueError('Pose receipt failed integrity: ' + str(paths[kind]))
    return record


def commit_bundle(output, key, identity, task, contacts, attribution, observations, elapsed):
    paths = bundle_paths(output, key)
    atomic_json(paths['contacts'], contacts, compressed=True)
    atomic_json(paths['attribution'], attribution, compressed=True)
    atomic_json(paths['observations'], observations)
    receipt = {'identity': identity, 'task': task,
               'files': {kind: digest(paths[kind]) for kind in ('contacts', 'attribution', 'observations')},
               'evaluated_utc': utc(), 'elapsed_s': elapsed,
               'event_count': None if contacts.get('events') is None else len(contacts['events']),
               'coverage_gaps': observations.get('coverage_gaps', [])}
    atomic_json(paths['receipt'], receipt)
    return receipt


def signed_plane_context(a, b):
    def values(triangle, points):
        normal = np.cross(triangle[1] - triangle[0], triangle[2] - triangle[0])
        length = np.linalg.norm(normal)
        return None if length <= 1e-14 else ((points - triangle[0]) @ (normal / length)).tolist()
    return {'a_vertices_to_b_plane_m': values(b, a), 'b_vertices_to_a_plane_m': values(a, b),
            'interpretation': 'Infinite supporting-plane context only; not finite-face penetration depth'}


def attribution(events, positions, basis, source_events, bind_events):
    rest, faces, origins = basis['rest'], basis['faces'], basis['original_face_ids']
    rows = []
    for pair, event in sorted(events.items()):
        a, b = pair
        ia, ib = faces[a], faces[b]
        shared = sum(any(np.array_equal(p, q) for q in rest[ib]) for p in rest[ia])
        source_event = source_events.get(pair)
        bind_event = bind_events.get(pair) if bind_events is not None else None
        mapped = []
        for witness in event['witnesses']:
            pa = np.asarray(witness['barycentric_a']) @ rest[ia]
            pb = np.asarray(witness['barycentric_b']) @ rest[ib]
            mapped.append({'source_barycentric_point_a_m': pa.tolist(),
                           'source_barycentric_point_b_m': pb.tolist(),
                           'source_separation_of_posed_intersection_barycentric_points_m': float(np.linalg.norm(pa - pb))})
        rows.append({'face_a': a, 'face_b': b,
            'relation_to_source_rest': 'same_face_pair_present' if source_event else 'face_pair_absent',
            'relation_to_candidate_bind': ('same_face_pair_present' if bind_event else 'face_pair_absent') if bind_events is not None else 'not_evaluated_for_this_baseline',
            'source_shared_exact_corner_count': int(shared),
            'original_meshy_face_ids': [int(origins[a]), int(origins[b])],
            'face_origin_legend': {'-1': 'appended repair face', '-2': 'no supplied original-face map'},
            'source_face_a_positions_m': rest[ia].tolist(), 'source_face_b_positions_m': rest[ib].tolist(),
            'source_witness_mapping': mapped, 'posed_signed_plane_context': signed_plane_context(positions[ia], positions[ib]),
            'source_rest_intersection_length_m': source_event['intersection_length_m'] if source_event else None,
            'source_rest_coplanar_area_m2': source_event['coplanar_overlap_area_m2'] if source_event else None,
            'intersection_length_change_from_source_rest_m': event['intersection_length_m'] - source_event['intersection_length_m'] if source_event else None,
            'coplanar_area_change_from_source_rest_m2': event['coplanar_overlap_area_m2'] - source_event['coplanar_overlap_area_m2'] if source_event else None})
    return {'events': rows, 'source_rest_pairs_absent_in_this_pose': [list(p) for p in sorted(set(source_events) - set(events))],
        'classification_limit': 'Pair identity and rest-space witnesses are attribution, not a harmless-contact classification. New neighboring pairs may describe an existing physical region; review actual surfaces.'}


def edge_extrema(positions, basis, minimum, maximum=None):
    lengths, edges = basis['rest_lengths'], basis['edges']
    keep = lengths >= minimum
    if maximum is not None:
        keep &= lengths < maximum
    ids = np.flatnonzero(keep)
    if not len(ids):
        return {'edge_count': 0}
    selected = edges[ids]
    posed = np.linalg.norm(positions[selected[:, 1]] - positions[selected[:, 0]], axis=1)
    ratios = posed / lengths[ids]
    def witness(index):
        k = ids[index]
        return {'vertices': edges[k].tolist(), 'rest_length_m': float(lengths[k]),
                'posed_length_m': float(posed[index]), 'ratio': float(ratios[index]),
                'length_change_m': float(posed[index] - lengths[k])}
    return {'edge_count': len(ids), 'maximum_ratio': witness(int(np.argmax(ratios))),
            'minimum_ratio': witness(int(np.argmin(ratios))),
            'maximum_absolute_length_change': witness(int(np.argmax(np.abs(posed - lengths[ids]))))}


def numeric_observations(positions, normals, basis, floor, previous=None, dt=None):
    ref, faces, pairs = basis['referenced'], basis['faces'], basis['seam_pairs']
    finite_p, finite_n = np.isfinite(positions).all(), np.isfinite(normals).all()
    result = {'all_position_rows_finite': bool(finite_p), 'all_normal_rows_finite': bool(finite_n), 'coverage_gaps': []}
    if not finite_p or not finite_n:
        result['nonfinite_position_rows'] = np.flatnonzero(~np.isfinite(positions).all(1)).tolist()
        result['nonfinite_normal_rows'] = np.flatnonzero(~np.isfinite(normals).all(1)).tolist()
        result['coverage_gaps'].append('Nonfinite pose; finite-surface metrics and triangle tests not performed')
        return result
    low = int(ref[np.argmin(positions[ref, 1])])
    tri = positions[faces]
    doubled_area = np.linalg.norm(np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]), axis=1)
    seam = np.linalg.norm(positions[pairs[:, 0]] - positions[pairs[:, 1]], axis=1) if len(pairs) else np.empty(0)
    result.update(minimum_surface_y_m=float(positions[low, 1]),
        minimum_surface_y_relative_to_ground_m=float(positions[low, 1] - floor),
        minimum_surface_witness={'vertex': low, 'position_m': positions[low].tolist()},
        referenced_vertices_below_ground=int((positions[ref, 1] < floor).sum()),
        referenced_vertices_more_than_10nm_below_ground=int((positions[ref, 1] < floor - 1e-8).sum()),
        surface_bounds_m=[positions[ref].min(0).tolist(), positions[ref].max(0).tolist()],
        maximum_coincident_separation_m=float(seam.max()) if len(seam) else 0.,
        coincidence_witness_vertices=pairs[int(np.argmax(seam))].tolist() if len(seam) else None,
        minimum_triangle_area_m2=float(doubled_area.min() / 2),
        degenerate_triangle_face_ids_at_core_threshold=np.flatnonzero(doubled_area <= 1e-14).tolist(),
        edge_strain_at_least_1mm=edge_extrema(positions, basis, .001),
        edge_strain_10nm_to_1mm=edge_extrema(positions, basis, np.nextafter(1e-8, np.inf), .001),
        maximum_referenced_normal_length_error=float(np.max(np.abs(np.linalg.norm(normals[ref], axis=1) - 1))))
    if result['degenerate_triangle_face_ids_at_core_threshold']:
        result['coverage_gaps'].append('Degenerate surface triangles have no reliable finite-area intersection classification')
    if previous is not None and dt is not None and dt > 0 and np.isfinite(previous).all():
        speed = np.linalg.norm(positions[ref] - previous[ref], axis=1) / dt
        k = int(np.argmax(speed))
        result['adjacent_sample_secant_speed'] = {'maximum_m_per_s': float(speed[k]), 'vertex': int(ref[k]),
            'sample_interval_s': dt, 'tiny_interval_below_1us': bool(dt < 1e-6),
            'interpretation': 'Finite secant, not analytic velocity; exact near-coincident key times are retained'}
    return result


def initialize_worker(plan_path):
    global STATE
    plan_path = Path(plan_path)
    plan = verify_plan(plan_path)
    with np.load(plan_path.parent / 'geometry-basis.npz', allow_pickle=False) as archive:
        basis = {key: archive[key] for key in archive.files}
    model = GLB(plan['candidate']['path'])
    STATE = {'plan': plan, 'output': plan_path.parent, 'basis': basis, 'model': model,
             'source_events': event_map(read_json(bundle_paths(plan_path.parent, 'rest_source')['contacts'])),
             'bind_events': event_map(read_json(bundle_paths(plan_path.parent, 'rest_candidate')['contacts']))}


def task_for(clip, index):
    return {'animation_index': clip['index'], 'clip': clip['name'], 'sample_index': index,
            'time_s': clip['times_s'][index], 'time_hex': float(clip['times_s'][index]).hex()}


def pose_key(clip, index):
    return f"clip_{clip['index']:03d}/pose_{index:06d}"


def evaluate_chunk(job):
    ai, indices = job
    plan, model, basis, output = (STATE[k] for k in ('plan', 'model', 'basis', 'output'))
    clip = next(c for c in plan['clips'] if c['index'] == ai)
    records, failures, previous, previous_index = [], [], None, None
    for index in indices:
        task = task_for(clip, index)
        key = pose_key(clip, index)
        started = time.monotonic()
        try:
            positions, normals = model.pose(ai, task['time_s'])
            dt = None
            if index:
                dt = task['time_s'] - clip['times_s'][index - 1]
                if previous_index != index - 1:
                    previous = model.pose(ai, clip['times_s'][index - 1])[0]
            metrics = numeric_observations(positions, normals, basis, plan['ground_y_m'], previous, dt)
            if metrics['all_position_rows_finite'] and metrics['all_normal_rows_finite']:
                events, stats = whole_surface_scan(positions, basis['faces'], plan['narrowphase_pair_batch'])
                if stats['degenerate_pairs_unclassified']:
                    metrics['coverage_gaps'].append('Degenerate triangle proposals remain unclassified')
                contacts = {'events': [events[p] for p in sorted(events)], 'stats': stats}
                source_context = attribution(events, positions, basis, STATE['source_events'], STATE['bind_events'])
            else:
                contacts = {'events': None, 'stats': None, 'status': 'UNTESTED_NONFINITE_POSE'}
                source_context = {'events': None, 'status': 'UNTESTED_NONFINITE_POSE'}
            records.append(commit_bundle(output, key, plan['identity'], task, contacts, source_context, metrics, time.monotonic() - started))
            previous, previous_index = positions, index
        except Exception as error:
            failure = {'identity': plan['identity'], 'task': task, 'exception': repr(error), 'traceback': traceback.format_exc()}
            atomic_json(output / 'errors' / (key.replace('/', '_') + '.json'), failure)
            failures.append(failure)
            previous, previous_index = None, None
    return {'completed': records, 'failures': failures}


def baseline_scan(plan, output):
    with np.load(output / 'geometry-basis.npz', allow_pickle=False) as archive:
        basis = {key: archive[key] for key in archive.files}
    source_model, model = GLB(plan['source']['path']), GLB(plan['candidate']['path'])
    source_events = {}
    for label, active in [('rest_source', source_model), ('rest_candidate', model)]:
        key = label
        task = {'kind': label, 'animation_index': None, 'time_s': 0.}
        existing = receipt_valid(output, key, plan['identity'], task)
        if existing:
            found = event_map(read_json(bundle_paths(output, key)['contacts']))
        else:
            began = time.monotonic()
            positions, normals = active.pose()
            found, stats = whole_surface_scan(positions, basis['faces'], plan['narrowphase_pair_batch'])
            observations = numeric_observations(positions, normals, basis, plan['ground_y_m'])
            if stats['degenerate_pairs_unclassified']:
                observations['coverage_gaps'].append('Degenerate triangle proposals remain unclassified')
            context = attribution(found, positions, basis, found if label == 'rest_source' else source_events,
                                  None if label == 'rest_source' else found)
            commit_bundle(output, key, plan['identity'], task,
                          {'events': [found[p] for p in sorted(found)], 'stats': stats}, context,
                          observations, time.monotonic() - began)
        if label == 'rest_source':
            source_events = found
        print(json.dumps({'stage': label, 'actual_rest_events_retained': len(found), 'quality_approval': 'NOT_PROVIDED'}), flush=True)


def loop_observations(plan, model, referenced):
    rows = []
    for clip in plan['clips']:
        end, ai = clip['end_s'], clip['index']
        first, last = model.pose(ai, 0.)[0], model.pose(ai, end)[0]
        delta = last[referenced] - first[referenced]
        lengths = np.linalg.norm(delta, axis=1)
        row = {'clip': clip['name'], 'animation_index': ai, 'duration_s': end,
               'raw_endpoint_max_displacement_m': float(lengths.max()),
               'raw_endpoint_rms_displacement_m': float(np.sqrt(np.mean(lengths ** 2))),
               'loop_intent': 'NOT_INFERRED'}
        anchor = plan['root_anchor']
        if anchor:
            node = anchor['node']
            drift = model.globals(ai, end)[node, :3, 3] - model.globals(ai, 0.)[node, :3, 3]
            adjusted = np.linalg.norm(delta - drift, axis=1)
            row.update(anchor=anchor, anchor_translation_delta_m=drift.tolist(),
                       anchor_translation_removed_endpoint_max_m=float(adjusted.max()),
                       anchor_translation_removed_endpoint_rms_m=float(np.sqrt(np.mean(adjusted ** 2))))
        if end > 0:
            dt = min(1. / plan['rate_hz'], end / 4)
            second, penultimate = model.pose(ai, dt)[0], model.pose(ai, end - dt)[0]
            initial_v = (second[referenced] - first[referenced]) / dt
            final_v = (last[referenced] - penultimate[referenced]) / dt
            row.update(endpoint_difference_interval_s=dt,
                       one_sided_surface_secant_velocity_jump_max_m_per_s=float(np.linalg.norm(initial_v - final_v, axis=1).max()))
        rows.append(row)
    return {'clips': rows, 'limit': 'Endpoint and finite-difference observations only; non-looping clips and Forward root travel are not declared defects.'}


def summarize(plan_path):
    plan_path = Path(plan_path).resolve()
    plan, output = verify_plan(plan_path), plan_path.parent
    result = {'schema': SCHEMA, 'identity': plan['identity'], 'candidate_sha256': plan['candidate']['sha256'],
              'source_sha256': plan['source']['sha256'], 'required_poses': plan['required_pose_count'],
              'clip_scope': plan['clip_scope'], 'omitted_clips': plan['omitted_clips'],
              'completed_poses': 0, 'clips': [], 'quality_approval': 'NOT_PROVIDED', 'limits': plan['limits']}
    for label in ('rest_source', 'rest_candidate'):
        receipt = receipt_valid(output, label, plan['identity'])
        result[label] = None if not receipt else {'actual_events_retained': receipt['event_count'],
             'receipt_sha256': digest(bundle_paths(output, label)['receipt']), 'coverage_gaps': receipt['coverage_gaps']}
    for clip in plan['clips']:
        row = {'animation_index': clip['index'], 'name': clip['name'], 'required_poses': clip['samples'],
               'completed_poses': 0, 'missing_sample_indices': [], 'event_occurrences': 0,
               'coverage_gap_poses': [], 'minimum_surface_y_relative_to_ground_m': None,
               'maximum_coincident_separation_m': 0., 'maximum_edge_ratio_at_least_1mm': None,
               'minimum_edge_ratio_at_least_1mm': None, 'maxima_witnesses': {},
               'new_to_source_rest_pair_occurrences': 0, 'shared_source_pair_occurrences': 0,
               'maximum_shared_source_intersection_segment_increase_m': None,
               'maximum_shared_source_coplanar_area_increase_m2': None,
               'distinct_event_pairs': set(), 'event_kinds': Counter()}
        for index in range(clip['samples']):
            key, task = pose_key(clip, index), task_for(clip, index)
            receipt = receipt_valid(output, key, plan['identity'], task)
            if not receipt:
                row['missing_sample_indices'].append(index)
                continue
            row['completed_poses'] += 1
            row['event_occurrences'] += receipt['event_count'] or 0
            if receipt['coverage_gaps']:
                row['coverage_gap_poses'].append({'index': index, 'gaps': receipt['coverage_gaps']})
            paths = bundle_paths(output, key)
            metrics, raw, context = (read_json(paths[k]) for k in ('observations', 'contacts', 'attribution'))
            if metrics.get('all_position_rows_finite') and metrics.get('all_normal_rows_finite'):
                comparisons = [
                    ('minimum_surface_y_relative_to_ground_m', metrics['minimum_surface_y_relative_to_ground_m'], min),
                    ('maximum_coincident_separation_m', metrics['maximum_coincident_separation_m'], max)]
                edge = metrics['edge_strain_at_least_1mm']
                if edge['edge_count']:
                    comparisons += [('maximum_edge_ratio_at_least_1mm', edge['maximum_ratio']['ratio'], max),
                                    ('minimum_edge_ratio_at_least_1mm', edge['minimum_ratio']['ratio'], min)]
                for field, value, operation in comparisons:
                    if row[field] is None or operation(row[field], value) != row[field]:
                        row[field] = value
                        row['maxima_witnesses'][field] = task
            for event in raw.get('events') or []:
                row['distinct_event_pairs'].add((event['face_a'], event['face_b']))
                row['event_kinds'][event['kind']] += 1
            for event in context.get('events') or []:
                if event['relation_to_source_rest'] == 'face_pair_absent':
                    row['new_to_source_rest_pair_occurrences'] += 1
                else:
                    row['shared_source_pair_occurrences'] += 1
                    for target, value_key in (
                        ('maximum_shared_source_intersection_segment_increase_m', 'intersection_length_change_from_source_rest_m'),
                        ('maximum_shared_source_coplanar_area_increase_m2', 'coplanar_area_change_from_source_rest_m2')):
                        value = event[value_key]
                        if row[target] is None or value > row[target]:
                            row[target] = value
                            row['maxima_witnesses'][target] = {**task, 'faces': [event['face_a'], event['face_b']]}
        row['distinct_event_pairs'] = [list(pair) for pair in sorted(row['distinct_event_pairs'])]
        row['event_kinds'] = dict(row['event_kinds'])
        result['clips'].append(row)
        result['completed_poses'] += row['completed_poses']
    complete = result['completed_poses'] == result['required_poses'] and result['rest_source'] is not None and result['rest_candidate'] is not None
    gaps = any(row['coverage_gap_poses'] for row in result['clips']) or any((result[k] or {}).get('coverage_gaps') for k in ('rest_source', 'rest_candidate'))
    result['coverage_status'] = ('ALL_SCHEDULED_POSES_EVALUATED_WITH_RECORDED_GAPS' if gaps else 'ALL_SCHEDULED_POSES_EVALUATED') if complete else 'INCOMPLETE'
    result['input_and_evaluator_hashes_unchanged'] = True
    atomic_json(output / 'summary.json', result)
    return result


@contextmanager
def output_lock(output):
    with (Path(output) / '.scan.lock').open('a') as stream:
        try:
            fcntl.flock(stream, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            raise ValueError('Another scan runner owns this output directory')
        yield


def run(plan_path, workers=5, chunk_size=4, max_new_poses=None):
    plan_path = Path(plan_path).resolve()
    plan, output = verify_plan(plan_path), plan_path.parent
    if not 1 <= workers <= min(6, os.cpu_count() or 1):
        raise ValueError('Worker count must be1–6 and no greater than available CPUs')
    if chunk_size < 1 or (max_new_poses is not None and max_new_poses < 0):
        raise ValueError('Invalid bounded execution settings')
    with output_lock(output):
        collision.conservative_aabb.library()  # Build once, before spawned workers.
        baseline_scan(plan, output)
        jobs, completed, total_to_run = [], 0, 0
        for clip in plan['clips']:
            pending = []
            for index in range(clip['samples']):
                if receipt_valid(output, pose_key(clip, index), plan['identity'], task_for(clip, index)):
                    completed += 1
                elif max_new_poses is None or total_to_run < max_new_poses:
                    pending.append(index)
                    total_to_run += 1
            jobs.extend((clip['index'], pending[start:start + chunk_size]) for start in range(0, len(pending), chunk_size))
        initial_completed, failed, began = completed, [], time.monotonic()
        def progress():
            state = {'identity': plan['identity'], 'completed_poses': completed,
                'required_poses': plan['required_pose_count'], 'resumed_completed_poses': initial_completed,
                'this_invocation_scheduled_poses': total_to_run, 'failed_pose_attempts': len(failed),
                'worker_limit': workers, 'elapsed_this_invocation_s': time.monotonic() - began,
                'updated_utc': utc(), 'quality_approval': 'NOT_PROVIDED'}
            atomic_json(output / 'progress.json', state)
            print(json.dumps(state), flush=True)
        progress()
        if jobs:
            with ProcessPoolExecutor(max_workers=workers, mp_context=multiprocessing.get_context('spawn'),
                                     initializer=initialize_worker, initargs=(str(plan_path),)) as executor:
                futures = {executor.submit(evaluate_chunk, job) for job in jobs}
                while futures:
                    done, futures = wait(futures, timeout=15., return_when=FIRST_COMPLETED)
                    for future in done:
                        try:
                            batch = future.result()
                            completed += len(batch['completed'])
                            failed.extend(batch['failures'])
                        except Exception as error:
                            failed.append({'exception': repr(error), 'traceback': traceback.format_exc()})
                    progress()
        verify_plan(plan_path)
        with np.load(output / 'geometry-basis.npz', allow_pickle=False) as archive:
            referenced = archive['referenced']
        if not (output / 'loop-observations.json').exists():
            atomic_json(output / 'loop-observations.json', loop_observations(plan, GLB(plan['candidate']['path']), referenced))
        result = summarize(plan_path)
        atomic_json(output / 'last-invocation.json', {'identity': plan['identity'],
                    'completed_before': initial_completed, 'scheduled': total_to_run,
                    'failures': failed, 'completed_after': result['completed_poses'],
                    'elapsed_s': time.monotonic() - began, 'finished_utc': utc()})
        return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    stages = parser.add_subparsers(dest='stage', required=True)
    prep = stages.add_parser('prepare')
    prep.add_argument('source', type=Path)
    prep.add_argument('candidate', type=Path)
    prep.add_argument('--source-sha256', required=True)
    prep.add_argument('--candidate-sha256', required=True)
    prep.add_argument('--out', type=Path, required=True)
    prep.add_argument('--rate', type=float, default=120.)
    prep.add_argument('--ground-y', type=float)
    prep.add_argument('--semantics', type=Path)
    prep.add_argument('--semantics-sha256')
    prep.add_argument('--face-map', type=Path)
    prep.add_argument('--face-map-sha256')
    prep.add_argument('--root-node')
    prep.add_argument('--pair-batch', type=int, default=50000)
    prep.add_argument('--clips', nargs='+', help='Explicit diagnostic subset; omitted exported clips remain untested')
    execute = stages.add_parser('run')
    execute.add_argument('plan', type=Path)
    execute.add_argument('--workers', type=int, default=5)
    execute.add_argument('--chunk-size', type=int, default=4)
    execute.add_argument('--max-new-poses', type=int)
    aggregate = stages.add_parser('summarize')
    aggregate.add_argument('plan', type=Path)
    args = parser.parse_args()
    if args.stage == 'prepare':
        output = prepare(args.source, args.candidate, args.out, args.source_sha256, args.candidate_sha256,
                         args.rate, args.ground_y, args.semantics, args.semantics_sha256,
                         args.face_map, args.face_map_sha256, args.root_node, args.pair_batch, args.clips)
        print(json.dumps({'plan': str(output), 'status': 'PREPARED_ONLY_NO_COLLISION_SCAN'}))
    else:
        result = run(args.plan, args.workers, args.chunk_size, args.max_new_poses) if args.stage == 'run' else summarize(args.plan)
        print(json.dumps({key: result[key] for key in ('coverage_status', 'completed_poses', 'required_poses', 'quality_approval')}))
        if result['coverage_status'] == 'INCOMPLETE':
            raise SystemExit(2)


if __name__ == '__main__':
    main()
