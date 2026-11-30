#!/usr/bin/env python3
"""Reproducible offline Walk/Run evidence; raw by default.

Four cases: Walk->Run and Run->Walk, both starting clips at phase 0 or 0.5.
Both clip clocks advance at normal speed during a 0.20 s smoothstep local-TRS
crossfade. Rotation blending uses shortest-arc SLERP. Diagnostic arrays contain
world positions/normals and all-node local/global transforms in float64.

The supported GLB evaluator and skin-normal convention are pinned in deps/
render_glb.py. Its near-coincident animation-key nlerp convention is reproduced
for single-clip sampling; the crossfade itself uses shortest-arc SLERP.
No source-motion comparator, runtime integration or collision approval is implied.
Optional --grounding sole-lift operates only on a frozen raw capture, writing a
separate declared world-Y translation and mechanical report without changing it.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
from pathlib import Path
import sys

import numpy as np
from scipy.spatial.transform import Rotation

ROOT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT / 'deps'))
from render_glb import GLB
from offline_skin_scan import coincident_pairs


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def smoothstep(elapsed, duration):
    u = float(np.clip(elapsed / duration, 0, 1))
    return u * u * (3 - 2 * u)


def shortest_slerp(a, b, fraction):
    a, b = np.asarray(a, float), np.asarray(b, float)
    a = a / np.linalg.norm(a, axis=-1, keepdims=True)
    b = b / np.linalg.norm(b, axis=-1, keepdims=True)
    dot = np.sum(a * b, axis=-1, keepdims=True)
    b = np.where(dot < 0, -b, b)
    dot = np.clip(np.abs(dot), 0, 1)
    angle = np.arccos(dot)
    sine = np.sin(angle)
    close = sine < 1e-10
    safe = np.where(close, 1., sine)
    spherical = (np.sin((1-fraction)*angle)*a + np.sin(fraction*angle)*b) / safe
    linear = a*(1-fraction) + b*fraction
    q = np.where(close, linear, spherical)
    return q / np.linalg.norm(q, axis=-1, keepdims=True)


def key_value(times, values, path, interpolation, t):
    """Match the pinned renderer for actual LINEAR tracks; correct STEP endpoint."""
    if len(times) == 1:
        return values[0].astype(float)
    t = float(np.clip(t, times[0], times[-1]))
    if interpolation == 'STEP':
        return values[min(len(times)-1, max(0, int(np.searchsorted(times, t, side='right')-1)))].astype(float)
    k = min(max(0, int(np.searchsorted(times, t, side='right')-1)), len(times)-2)
    f = (t-times[k])/(times[k+1]-times[k])
    a, b = values[k].astype(float), values[k+1].astype(float)
    if path != 'rotation':
        return a*(1-f) + b*f
    dot = float(a @ b)
    if dot < 0:
        b, dot = -b, -dot
    if dot > .9995:
        q = a*(1-f) + b*f
        return q / np.linalg.norm(q)
    angle = math.acos(np.clip(dot, -1, 1))
    return (math.sin((1-f)*angle)*a + math.sin(f*angle)*b) / math.sin(angle)


class OfflineMixer:
    def __init__(self, model):
        self.model = model
        self.nodes = model.j['nodes']
        self.parents, self.fixed = {}, {}
        self.translation = np.array([n.get('translation', [0, 0, 0]) for n in self.nodes], float)
        self.rotation = np.array([n.get('rotation', [0, 0, 0, 1]) for n in self.nodes], float)
        self.scale = np.array([n.get('scale', [1, 1, 1]) for n in self.nodes], float)
        for i, n in enumerate(self.nodes):
            for c in n.get('children', []):
                if c in self.parents:
                    raise ValueError('Multiple node parents are unsupported')
                self.parents[c] = i
            if 'matrix' in n:
                matrix = np.array(n['matrix'], float).reshape(4, 4).T
                scales = np.linalg.norm(matrix[:3, :3], axis=0)
                if np.min(scales) <= 0:
                    raise ValueError('Singular fixed node matrix')
                if np.linalg.det(matrix[:3, :3]) < 0:
                    scales[-1] *= -1
                rotation = matrix[:3, :3] / scales
                if np.max(np.abs(rotation.T @ rotation - np.eye(3))) > 1e-8:
                    raise ValueError('Fixed matrix shear is unsupported')
                self.translation[i] = matrix[:3, 3]
                self.rotation[i] = Rotation.from_matrix(rotation).as_quat()
                self.scale[i] = scales
                self.fixed[i] = matrix
        self.animations, self.tracks = {}, {}
        for i, animation in enumerate(model.j.get('animations', [])):
            name = animation.get('name', str(i))
            if name in self.animations:
                raise ValueError('Duplicate clip names')
            self.animations[name] = i
            tracks = []
            for channel in animation['channels']:
                target = channel['target']
                if target['node'] in self.fixed:
                    raise ValueError('Animated matrix nodes are unsupported')
                sampler = animation['samplers'][channel['sampler']]
                interpolation = sampler.get('interpolation', 'LINEAR')
                if interpolation not in ['LINEAR', 'STEP']:
                    raise ValueError('Only LINEAR/STEP tracks are supported')
                tracks.append((target['node'], target['path'],
                               model.acc(sampler['input'])[:, 0],
                               model.acc(sampler['output']), interpolation))
            self.tracks[name] = tracks

    def sample_local(self, name, t):
        trs = {'translation': self.translation.copy(), 'rotation': self.rotation.copy(),
               'scale': self.scale.copy()}
        for node, path, times, values, interpolation in self.tracks[name]:
            trs[path][node] = key_value(times, values, path, interpolation, t)
        return trs['translation'], trs['rotation'], trs['scale']

    def matrices(self, translation, rotation, scale):
        count = len(self.nodes)
        local = np.broadcast_to(np.eye(4), (count, 4, 4)).copy()
        local[:, :3, :3] = Rotation.from_quat(rotation).as_matrix() * scale[:, None, :]
        local[:, :3, 3] = translation
        for i, matrix in self.fixed.items():
            local[i] = matrix
        worlds, active = {}, set()
        def visit(i):
            if i in worlds:
                return worlds[i]
            if i in active:
                raise ValueError('Node hierarchy contains a cycle')
            active.add(i)
            worlds[i] = visit(self.parents[i]) @ local[i] if i in self.parents else local[i]
            active.remove(i)
            return worlds[i]
        return local, np.array([visit(i) for i in range(count)])

    def skin(self, worlds):
        model = self.model
        mats = worlds[model.skin['joints']] @ model.ibm
        blended = np.einsum('vk,vkij->vij', model.weights, mats[model.joints])
        positions = np.einsum('vij,vj->vi', blended[:, :3, :3], model.pos) + blended[:, :3, 3]
        linear = blended[:, :3, :3]
        gram = np.einsum('nji,njk->nik', mats[:, :3, :3], mats[:, :3, :3])
        isotropic = np.trace(gram, axis1=1, axis2=2)[:, None, None] / 3 * np.eye(3)
        if np.max(np.abs(gram-isotropic)) > 1e-5:
            linear = np.linalg.inv(linear).transpose(0, 2, 1)
        normals = np.einsum('vij,vj->vi', linear, model.norm)
        normals /= np.maximum(np.linalg.norm(normals, axis=1, keepdims=True), 1e-15)
        return positions, normals

    def evaluate(self, from_clip, to_clip, phase, elapsed, duration=.2):
        da = self.model.duration(self.animations[from_clip])
        db = self.model.duration(self.animations[to_clip])
        ta, tb = (phase*da+elapsed) % da, (phase*db+elapsed) % db
        at, ar, az = self.sample_local(from_clip, ta)
        bt, br, bz = self.sample_local(to_clip, tb)
        weight = smoothstep(elapsed, duration)
        translation = at*(1-weight) + bt*weight
        rotation = shortest_slerp(ar, br, weight)
        scale = az*(1-weight) + bz*weight
        local, worlds = self.matrices(translation, rotation, scale)
        positions, normals = self.skin(worlds)
        return {'positions': positions, 'normals': normals, 'translation': translation,
                'rotation': rotation, 'scale': scale, 'local': local, 'global': worlds,
                'from_time': ta, 'to_time': tb, 'weight': weight}


def verify(mixer):
    rows = []
    for clip in ['Walk', 'Run']:
        ai = mixer.animations[clip]
        duration = mixer.model.duration(ai)
        for t in [0., 1/960, duration*.5, duration-1/960, duration]:
            _, worlds = mixer.matrices(*mixer.sample_local(clip, t))
            positions, normals = mixer.skin(worlds)
            expected_worlds = mixer.model.globals(ai, t)
            expected_positions, expected_normals = mixer.model.pose(ai, t)
            rows.append({'clip': clip, 'time': t,
                         'globalMaxAbsError': float(np.max(np.abs(worlds-expected_worlds))),
                         'positionMaxAbsError': float(np.max(np.abs(positions-expected_positions))),
                         'normalMaxAbsError': float(np.max(np.abs(normals-expected_normals)))})
    endpoints = []
    for first, second in [('Walk', 'Run'), ('Run', 'Walk')]:
        for phase in [0., .5]:
            for t, clip in [(0., first), (.2, second)]:
                actual = mixer.evaluate(first, second, phase, t)
                sample = actual['from_time'] if t == 0 else actual['to_time']
                expected, _ = mixer.model.pose(mixer.animations[clip], sample)
                endpoints.append({'from': first, 'to': second, 'phase': phase, 'elapsed': t,
                                  'positionMaxAbsError': float(np.max(np.abs(actual['positions']-expected)))})
    q0 = np.array([0., 0., 0., 1.])
    q1 = Rotation.from_euler('z', 120, degrees=True).as_quat()
    q_expected = Rotation.from_euler('z', 30, degrees=True).as_quat()
    q_actual = shortest_slerp(q0, q1, .25)
    arc_error = float(np.max(np.abs(Rotation.from_quat(q_actual).as_matrix()-Rotation.from_quat(q_expected).as_matrix())))
    antipodal = shortest_slerp(q1, -q1, .37)
    antipodal_error = float(np.max(np.abs(Rotation.from_quat(antipodal).as_matrix()-Rotation.from_quat(q1).as_matrix())))
    passed = (all(max(x['globalMaxAbsError'], x['positionMaxAbsError'], x['normalMaxAbsError']) < 1e-11 for x in rows)
              and all(x['positionMaxAbsError'] < 1e-11 for x in endpoints)
              and max(arc_error, antipodal_error) < 1e-12
              and [smoothstep(t, .2) for t in [-.1, 0, .2, .3]] == [0., 0., 1., 1.])
    return {'pass': passed, 'singleClipReferenceComparisons': rows, 'unmixedEndpoints': endpoints,
            'knownSlerpMatrixMaxAbsError': arc_error, 'antipodalSlerpMatrixMaxAbsError': antipodal_error,
            'smoothstepEndpointDerivativeAnalyticallyZero': True,
            'scope': 'Implementation calibration against the pinned evaluator, not independent character approval.'}


def sample_times(rate, duration=.2):
    base = np.linspace(0, duration, math.ceil(duration*rate)+1)
    offsets = np.array([1/rate, 1/(2*rate), 1/(4*rate), 1/(8*rate)])
    return np.unique(np.round(np.r_[base, -offsets, offsets, duration-offsets, duration+offsets], 15))


def contact_intent_at(intent, clip, t, duration):
    if intent is None or clip not in intent:
        return None
    samples = intent[clip]['samples']
    index = min(len(samples)-1, max(0, round(t/duration*(len(samples)-1))))
    return {'sourceSampleIndex': index, 'method': 'Nearest authored intent sample; no blended stance decision inferred',
            'left': samples[index].get('L'), 'right': samples[index].get('R')}


def capture_case(mixer, first, second, phase, times, floor, out, intent=None):
    model = mixer.model
    referenced = np.unique(model.faces)
    rest, _ = model.pose()
    edges = np.unique(np.sort(np.concatenate((model.faces[:, [0, 1]], model.faces[:, [1, 2]],
                                              model.faces[:, [2, 0]])), axis=1), axis=0)
    rest_lengths = np.linalg.norm(rest[edges[:, 1]]-rest[edges[:, 0]], axis=1)
    keep = rest_lengths > 1e-8
    edges, rest_lengths = edges[keep], rest_lengths[keep]
    local_pairs, _ = coincident_pairs(model.pos[referenced])
    pairs = referenced[local_pairs]
    feet = {}
    for side, suffix in [('left', 'L'), ('right', 'R')]:
        names = [f'Foot.{suffix}', f'Toe.{suffix}', f'ToeEnd.{suffix}']
        indices = [i for i, node in enumerate(model.skin['joints']) if model.j['nodes'][node].get('name') in names]
        if not indices:
            raise ValueError(f'No explicit foot joints for {side}')
        totals = np.where(np.isin(model.joints, indices), model.weights, 0).sum(1)
        feet[side] = referenced[totals[referenced] >= .5]
        if not len(feet[side]):
            raise ValueError(f'No weighted foot surface for {side}')
    count, vertices, nodes = len(times), len(model.pos), len(model.j['nodes'])
    arrays = {'elapsed_times': times.astype(np.float64),
              'positions': np.empty((count, vertices, 3), np.float64),
              'normals': np.empty((count, vertices, 3), np.float64),
              'local_translations': np.empty((count, nodes, 3), np.float64),
              'local_rotations_xyzw': np.empty((count, nodes, 4), np.float64),
              'local_scales': np.empty((count, nodes, 3), np.float64),
              'local_matrices': np.empty((count, nodes, 4, 4), np.float64),
              'global_matrices': np.empty((count, nodes, 4, 4), np.float64),
              'from_clip_times': np.empty(count, np.float64),
              'to_clip_times': np.empty(count, np.float64),
              'blend_weights': np.empty(count, np.float64),
              'referenced_vertex_indices': referenced.astype(np.int64)}
    mapping = {'positions': 'positions', 'normals': 'normals', 'local_translations': 'translation',
               'local_rotations_xyzw': 'rotation', 'local_scales': 'scale', 'local_matrices': 'local',
               'global_matrices': 'global', 'from_clip_times': 'from_time',
               'to_clip_times': 'to_time', 'blend_weights': 'weight'}
    frames = []
    for k, t in enumerate(times):
        sample = mixer.evaluate(first, second, phase, float(t))
        for target, source in mapping.items():
            arrays[target][k] = sample[source]
        if any(not np.isfinite(sample[key]).all() for key in ['positions', 'normals', 'local', 'global']):
            raise ValueError('Non-finite mixed surface/transform')
        positions = sample['positions']
        low = int(referenced[np.argmin(positions[referenced, 1])])
        lengths = np.linalg.norm(positions[edges[:, 1]]-positions[edges[:, 0]], axis=1)
        ratios = lengths / rest_lengths
        highest, lowest = int(np.argmax(ratios)), int(np.argmin(ratios))
        frame = {'elapsed': float(t), 'fromClipTime': sample['from_time'], 'toClipTime': sample['to_time'],
                 'blendWeight': sample['weight'], 'minimumY': float(positions[low, 1]),
                 'minimumYRelativeToOriginalFloor': float(positions[low, 1]-floor),
                 'floorWitnessVertex': low,
                 'verticesStrictlyBelowOriginalFloor': int(np.count_nonzero(positions[referenced, 1] < floor)),
                 'verticesMoreThan1MicrometreBelowFloor': int(np.count_nonzero(positions[referenced, 1] < floor-1e-6)),
                 'maximumEdgeRatio': float(ratios[highest]), 'maximumEdgeVertices': edges[highest].tolist(),
                 'maximumEdgeRestLength': float(rest_lengths[highest]), 'maximumEdgePosedLength': float(lengths[highest]),
                 'minimumEdgeRatio': float(ratios[lowest]), 'minimumEdgeVertices': edges[lowest].tolist(),
                 'minimumEdgeRestLength': float(rest_lengths[lowest]), 'minimumEdgePosedLength': float(lengths[lowest]),
                 'maximumExactCoincidenceSeparation': float(np.linalg.norm(positions[pairs[:, 1]]-positions[pairs[:, 0]], axis=1).max()) if len(pairs) else 0.,
                 'feet': {}}
        for side, indices in feet.items():
            near = indices[positions[indices, 1] <= floor+.001]
            foot = {'weightedSurfaceVertices': len(indices),
                    'minimumYRelativeToFloor': float(positions[indices, 1].min()-floor),
                    'verticesWithinOrBelow1mmFloorBand': len(near),
                    'centroid': positions[indices].mean(0).tolist()}
            if k and len(near):
                speed = (positions[near]-arrays['positions'][k-1, near])/(times[k]-times[k-1])
                foot['nearFloorHorizontalWorldSpeedMax'] = float(np.linalg.norm(speed[:, [0, 2]], axis=1).max())
            frame['feet'][side] = foot
        frame['fromContactIntent'] = contact_intent_at(intent, first, sample['from_time'], model.duration(mixer.animations[first]))
        frame['toContactIntent'] = contact_intent_at(intent, second, sample['to_time'], model.duration(mixer.animations[second]))
        frames.append(frame)
    endpoint_velocities = []
    for boundary in [0., .2]:
        zero = int(np.argmin(np.abs(times-boundary)))
        for delta in [1/960, 1/480, 1/240]:
            left, right = int(np.argmin(np.abs(times-(boundary-delta)))), int(np.argmin(np.abs(times-(boundary+delta))))
            if max(abs(times[left]-(boundary-delta)), abs(times[right]-(boundary+delta))) > 1e-12:
                continue
            lvel = (arrays['positions'][zero, referenced]-arrays['positions'][left, referenced])/delta
            rvel = (arrays['positions'][right, referenced]-arrays['positions'][zero, referenced])/delta
            difference = np.linalg.norm(rvel-lvel, axis=1)
            i = int(np.argmax(difference))
            endpoint_velocities.append({'boundary': boundary, 'differenceWindowSeconds': delta,
                                        'oneSidedVelocityDifferenceMax': float(difference[i]),
                                        'vertex': int(referenced[i]),
                                        'interpretation': 'Raw finite-difference evidence; no pass threshold or smoothing applied'})
    out.mkdir(parents=True, exist_ok=True)
    archive = out/'poses_float64.npz'
    np.savez_compressed(archive, **arrays)
    low = min(frames, key=lambda x: x['minimumYRelativeToOriginalFloor'])
    high_edge = max(frames, key=lambda x: x['maximumEdgeRatio'])
    low_edge = min(frames, key=lambda x: x['minimumEdgeRatio'])
    report = {'fromClip': first, 'toClip': second, 'initialPhaseBothClips': phase,
              'transitionSeconds': .2, 'sampleCount': len(times), 'arrayFile': archive.name,
              'arraySha256': sha(archive), 'arrayBytes': archive.stat().st_size,
              'arraySchema': {k: {'shape': list(v.shape), 'dtype': str(v.dtype)} for k, v in arrays.items()},
              'rawMinimumFloorWitness': low, 'rawMaximumStrainWitness': high_edge,
              'rawMinimumStrainWitness': low_edge, 'endpointVelocityEvidence': endpoint_velocities,
              'frames': frames, 'groundCorrectionApplied': False,
              'qualityApproval': 'NOT_APPROVED_RAW_TRANSITION_EVIDENCE'}
    (out/'measurements.json').write_text(json.dumps(report, indent=2, allow_nan=False)+'\n')
    return {k: report[k] for k in ['fromClip', 'toClip', 'initialPhaseBothClips', 'sampleCount',
                                  'arrayFile', 'arraySha256', 'arrayBytes', 'rawMinimumFloorWitness',
                                  'rawMaximumStrainWitness', 'rawMinimumStrainWitness']}


def smooth_floor_lift(penetration, half_width=.00025):
    """C1 upper envelope of max(0, penetration), not a temporal filter.

    The middle segment is above the nonnegative penetration by <=half_width/4.
    It does not guarantee temporal C1 when the active minimum vertex changes.
    """
    if not math.isfinite(half_width) or half_width <= 0:
        raise ValueError('Ground smoothing half-width must be positive and finite')
    x = np.asarray(penetration, np.float64)
    return np.where(x <= -half_width, 0.,
                    np.where(x >= half_width, x, (x+half_width)**2/(4*half_width)))


def ground_saved_capture(args, model, original_floor):
    """Separate declared postprocess; never modifies raw arrays or input GLBs."""
    raw_manifest_path = args.raw_manifest.resolve()
    raw_root, output = raw_manifest_path.parent, args.out.resolve()
    if output == raw_root or raw_root in output.parents:
        raise ValueError('Grounded evidence must use a separate directory outside the raw capture')
    if output.exists() and any(output.iterdir()):
        raise ValueError('Grounded output directory must be empty; preserve prior evidence')
    raw_manifest = json.loads(raw_manifest_path.read_text())
    candidate_hash, source_hash = sha(args.candidate), sha(args.source)
    if raw_manifest['candidateSha256'] != candidate_hash or raw_manifest['originalSourceSha256'] != source_hash:
        raise ValueError('Raw capture hashes do not match the supplied immutable GLBs')
    if raw_manifest['floorY'] != original_floor:
        raise ValueError('Raw capture floor differs from the original source floor')
    if raw_manifest.get('groundCorrectionApplied') or len(raw_manifest['cases']) != 4:
        raise ValueError('Expected the four uncorrected raw transition cases')
    frozen_paths = [args.candidate.resolve(), args.source.resolve(), raw_manifest_path]
    for case in raw_manifest['cases']:
        folder = raw_root/case['directory']
        frozen_paths.extend((folder/case['arrayFile'], folder/'measurements.json'))
    frozen_before = {str(p): sha(p) for p in frozen_paths}
    referenced = np.unique(model.faces)
    feet = {}
    for side, suffix in [('left', 'L'), ('right', 'R')]:
        allowed = {f'Foot.{suffix}', f'Toe.{suffix}', f'ToeEnd.{suffix}'}
        joints = [i for i, node in enumerate(model.skin['joints'])
                  if model.j['nodes'][node].get('name') in allowed]
        total = np.where(np.isin(model.joints, joints), model.weights, 0).sum(1)
        feet[side] = referenced[total[referenced] >= .5]
        if not len(feet[side]):
            raise ValueError(f'No explicit referenced foot candidates for {side}')
    sole_candidates = np.unique(np.r_[feet['left'], feet['right']])
    width = args.ground_smoothing_m
    probes = np.array([-2*width, -width, 0., width, 2*width])
    expected = np.array([0., 0., width/4, width, 2*width])
    formula_pass = bool(np.allclose(smooth_floor_lift(probes, width), expected, rtol=0, atol=1e-18))
    output.mkdir(parents=True, exist_ok=True)
    result = {
        'status': 'DECLARED_GROUNDING_POSTPROCESS_PENDING', 'candidateSha256': candidate_hash,
        'originalSourceSha256': source_hash, 'groundingCodeSha256': sha(__file__),
        'rawMixerCodeSha256': raw_manifest['codeSha256'], 'rawManifestSha256': sha(raw_manifest_path),
        'rawManifest': str(args.raw_manifest), 'floorY': original_floor,
        'mode': 'ONE_COMMON_WORLD_Y_TRANSLATION_AFTER_RAW_LOCAL_TRS_MIX',
        'formula': 'x=floorY-minReferencedFootY; lift=0 if x<=-a, x if x>=a, otherwise (x+a)^2/(4a)',
        'smoothingHalfWidthMetres': width, 'maximumExtraClearanceMetres': width/4,
        'formulaVerificationPass': formula_pass,
        'smoothnessLimit': 'Lift is C1 as a function of penetration. Switching the minimum vertex or raw animation derivatives can still change temporal derivatives; measured below.',
        'soleCandidateDefinition': 'All referenced vertices with summed Foot/Toe/ToeEnd influence >=0.5. The active lowest candidate is the measured sole/contact sample for each captured pose.',
        'soleCandidateCount': len(sole_candidates), 'footCandidateCounts': {k: len(v) for k, v in feet.items()},
        'transformConvention': 'One virtual presentation parent multiplies every raw global matrix. Existing local TRS/matrices are unchanged beneath this parent.',
        'rawFilesFrozenSha256': frozen_before, 'groundCorrectionApplied': True,
        'sourceGLBModified': False, 'rawDataModified': False,
        'qualityApproval': 'MECHANICAL_GROUNDING_TEST_ONLY_NO_VISUAL_OR_RUNTIME_APPROVAL',
        'scope': raw_manifest['scope'], 'renderingAndDenseCollisionStatus': 'HELD_PENDING_NEW_RIG_CLEARANCE',
        'cases': []}
    for case in raw_manifest['cases']:
        raw_file = raw_root/case['directory']/case['arrayFile']
        if sha(raw_file) != case['arraySha256']:
            raise ValueError('Raw pose archive hash mismatch')
        with np.load(raw_file, allow_pickle=False) as z:
            raw = {k: z[k] for k in z.files}
        if not np.array_equal(raw['referenced_vertex_indices'], referenced):
            raise ValueError('Referenced vertex inventory differs from raw capture')
        positions, times = raw['positions'], raw['elapsed_times']
        sole_local = np.argmin(positions[:, sole_candidates, 1], axis=1)
        active = sole_candidates[sole_local]
        sole_y = positions[np.arange(len(times)), active, 1]
        lift = smooth_floor_lift(original_floor-sole_y, width)
        corrected = dict(raw)
        corrected_positions = positions.copy()
        corrected_positions[:, :, 1] += lift[:, None]
        corrected['positions'] = corrected_positions
        corrected_globals = raw['global_matrices'].copy()
        corrected_globals[:, :, 1, 3] += lift[:, None]
        corrected['global_matrices'] = corrected_globals
        presentation = np.broadcast_to(np.eye(4), (len(times), 4, 4)).copy()
        presentation[:, 1, 3] = lift
        corrected['presentation_parent_matrices'] = presentation
        corrected['ground_lift_y'] = lift
        corrected['active_sole_vertex_indices'] = active
        corrected['sole_candidate_indices'] = sole_candidates.astype(np.int64)
        velocity = np.gradient(lift, times, edge_order=2)
        acceleration = np.gradient(velocity, times, edge_order=2)
        corrected['ground_lift_velocity_y_finite_difference'] = velocity
        corrected['ground_lift_acceleration_y_finite_difference'] = acceleration
        corrected_sole_y = corrected_positions[np.arange(len(times)), active, 1]
        raw_relative = positions - positions[:, referenced[0]:referenced[0]+1, :]
        new_relative = corrected_positions - corrected_positions[:, referenced[0]:referenced[0]+1, :]
        rigid_error = float(np.max(np.abs(new_relative-raw_relative)))
        delta = corrected_positions-positions
        delta[:, :, 1] -= lift[:, None]
        translation_error = float(np.max(np.abs(delta)))
        global_error = float(np.max(np.abs(corrected_globals - np.einsum('fij,fnjk->fnik', presentation, raw['global_matrices']))))
        endpoints = [int(np.argmin(np.abs(times-t))) for t in [0., .2]]
        frames = []
        for k, t in enumerate(times):
            foot = {}
            for side, indices in feet.items():
                a, b = positions[k, indices, 1]-original_floor, corrected_positions[k, indices, 1]-original_floor
                foot[side] = {'rawMinimumRelativeY': float(a.min()),
                              'groundedMinimumRelativeY': float(b.min()),
                              'rawVerticesWithinOrBelow1mmFloorBand': int(np.count_nonzero(a <= .001)),
                              'groundedVerticesWithinOrBelow1mmFloorBand': int(np.count_nonzero(b <= .001))}
            frames.append({'elapsed': float(t), 'commonWorldLiftY': float(lift[k]),
                           'liftVelocityFiniteDifference': float(velocity[k]),
                           'liftAccelerationFiniteDifference': float(acceleration[k]),
                           'activeSoleVertex': int(active[k]),
                           'rawSoleRelativeY': float(sole_y[k]-original_floor),
                           'groundedSoleRelativeY': float(corrected_sole_y[k]-original_floor),
                           'rawWholeSurfaceRelativeY': float(positions[k, referenced, 1].min()-original_floor),
                           'groundedWholeSurfaceRelativeY': float(corrected_positions[k, referenced, 1].min()-original_floor),
                           'feet': foot})
        checks = {
            'oneCommonTranslationAllVertices': translation_error <= 1e-14,
            'relativeGeometryPreserved': rigid_error <= 1e-14,
            'normalsUnchanged': np.array_equal(corrected['normals'], raw['normals']),
            'horizontalCoordinatesUnchanged': np.array_equal(corrected_positions[:, :, [0, 2]], positions[:, :, [0, 2]]),
            'existingLocalMatricesUnchanged': np.array_equal(corrected['local_matrices'], raw['local_matrices']),
            'globalMatricesEqualPresentationTimesRaw': global_error <= 1e-14,
            'nonnegativeCommonLift': bool(np.min(lift) >= 0),
            'measuredSolesAtOrAboveFloorWithinRoundoff': bool(np.min(corrected_sole_y-original_floor) >= -1e-14),
            'wholeSurfaceAtOrAboveFloorWithinRoundoff': bool(np.min(corrected_positions[:, referenced, 1])-original_floor >= -1e-14),
            'blendEndpointLiftsZero': bool(np.all(lift[endpoints] == 0)),
        }
        folder = output/case['directory']
        folder.mkdir()
        archive = folder/'grounded_poses_float64.npz'
        np.savez_compressed(archive, **corrected)
        report = {'directory': case['directory'], 'fromClip': case['fromClip'], 'toClip': case['toClip'],
                  'initialPhaseBothClips': case['initialPhaseBothClips'], 'samples': len(times),
                  'rawArchiveSha256': case['arraySha256'], 'correctedArchive': archive.name,
                  'correctedArchiveSha256': sha(archive), 'correctedArchiveBytes': archive.stat().st_size,
                  'maximumLiftY': float(lift.max()), 'maximumAbsoluteLiftVelocity': float(np.max(np.abs(velocity))),
                  'maximumAbsoluteLiftAcceleration': float(np.max(np.abs(acceleration))),
                  'endpointLifts': lift[endpoints].tolist(),
                  'rawMinimumWholeSurfaceRelativeY': min(x['rawWholeSurfaceRelativeY'] for x in frames),
                  'correctedMinimumWholeSurfaceRelativeY': min(x['groundedWholeSurfaceRelativeY'] for x in frames),
                  'positionCommonTranslationResidualMax': translation_error,
                  'relativeGeometryResidualMax': rigid_error, 'globalPresentationResidualMax': global_error,
                  'rawStrainWitnessesRemainUncorrected': True,
                  'strainMeaning': 'Uniform translation preserves all within-pose edge lengths and relative geometry. The raw body/hand strain is not repaired.',
                  'mechanicalChecks': checks, 'mechanicalPass': all(checks.values()), 'frames': frames,
                  'qualityApproval': 'NO_RENDERED_OR_COLLISION_OR_RUNTIME_APPROVAL'}
        (folder/'grounding-measurements.json').write_text(json.dumps(report, indent=2, allow_nan=False)+'\n')
        result['cases'].append({k: v for k, v in report.items() if k != 'frames'})
        print(json.dumps({'groundedCase': case['directory'], 'maximumLiftY': report['maximumLiftY'],
                          'correctedMinimumY': report['correctedMinimumWholeSurfaceRelativeY'],
                          'mechanicalPass': report['mechanicalPass']}), flush=True)
        (output/'manifest.partial.json').write_text(json.dumps(result, indent=2)+'\n')
    result['rawAndGLBHashesUnchanged'] = frozen_before == {str(p): sha(p) for p in frozen_paths}
    result['mechanicalPass'] = formula_pass and result['rawAndGLBHashesUnchanged'] and all(c['mechanicalPass'] for c in result['cases'])
    result['status'] = 'DECLARED_GROUNDING_MECHANICALLY_VERIFIED_REVIEW_HELD' if result['mechanicalPass'] else 'GROUNDING_MECHANICAL_FAILURE'
    (output/'manifest.json').write_text(json.dumps(result, indent=2, allow_nan=False)+'\n')
    if not result['mechanicalPass']:
        raise ValueError('Grounding mechanical verification failed; raw data retained')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('candidate', type=Path)
    parser.add_argument('--source', type=Path, required=True, help='Original unrigged source; fixed floor reference only')
    parser.add_argument('--out', type=Path, required=True)
    parser.add_argument('--expected-sha256')
    parser.add_argument('--contact-intent', type=Path)
    parser.add_argument('--rate', type=float, default=120)
    parser.add_argument('--verify-only', action='store_true')
    parser.add_argument('--grounding', choices=['none', 'sole-lift'], default='none',
                        help='Explicit separate postprocess; default raw capture is never grounded')
    parser.add_argument('--raw-manifest', type=Path, help='Frozen raw manifest required for sole-lift')
    parser.add_argument('--ground-smoothing-m', type=float, default=.00025,
                        help='C1 positive-part half-width in metres; default 0.25 mm')
    args = parser.parse_args()
    if not math.isfinite(args.rate) or args.rate < 120:
        raise ValueError('Sample rate must be at least 120 Hz')
    frozen_hash, source_hash = sha(args.candidate), sha(args.source)
    if args.expected_sha256 and frozen_hash != args.expected_sha256:
        raise ValueError('Candidate does not match expected frozen hash')
    model, source = GLB(args.candidate), GLB(args.source)
    if model.skin is None or source.skin is not None:
        raise ValueError('Expected a skinned candidate and unrigged original source')
    mixer = OfflineMixer(model)
    if not {'Walk', 'Run'} <= set(mixer.animations):
        raise ValueError('Walk and Run clips are required')
    original_world, _ = source.pose()
    floor = float(original_world[np.unique(source.faces), 1].min())
    if args.grounding != 'none':
        if not args.raw_manifest or args.verify_only:
            raise ValueError('sole-lift requires --raw-manifest and cannot use --verify-only')
        ground_saved_capture(args, model, floor)
        return
    if args.raw_manifest:
        raise ValueError('--raw-manifest is only valid with explicit --grounding sole-lift')
    args.out.mkdir(parents=True, exist_ok=True)
    validation = verify(mixer)
    (args.out/'implementation-verification.json').write_text(json.dumps(validation, indent=2)+'\n')
    if not validation['pass']:
        raise ValueError('Implementation calibration failed; see verification report')
    print(json.dumps({'implementationVerification': 'PASS', 'originalSourceFloorY': floor}), flush=True)
    intent = json.loads(args.contact_intent.read_text()) if args.contact_intent else None
    times = sample_times(args.rate)
    core = times[(times >= 0) & (times <= .2)]
    manifest = {'status': 'IMPLEMENTATION_VERIFIED_RAW_CAPTURE_PENDING', 'candidateSha256': frozen_hash,
                'originalSourceSha256': source_hash, 'codeSha256': sha(__file__),
                'rendererHelperSha256': sha(ROOT/'deps/render_glb.py'),
                'coincidenceHelperSha256': sha(ROOT/'offline_skin_scan.py'),
                'contactIntentSha256': sha(args.contact_intent) if args.contact_intent else None,
                'floorY': floor, 'floorPolicy': 'Fixed original source referenced surface minimum; no translation or grounding correction',
                'method': 'Normal-rate wrapped clip clocks; smoothstep over0.20s; local translation/scale linear, rotation shortest-arc SLERP; exported four-influence skin',
                'rateRequestedHz': args.rate, 'coreMaximumSampleGapSeconds': float(np.diff(core).max()),
                'elapsedTimes': times.tolist(), 'endpointNeighborhoodSeconds': [1/args.rate, 1/(2*args.rate), 1/(4*args.rate), 1/(8*args.rate)],
                'nodeNamesByIndex': [n.get('name') for n in model.j['nodes']],
                'staticMatrixNodeIndices': list(mixer.fixed), 'matrixConvention': 'NumPy row,column matrices acting on column vectors; world = parentWorld @ local',
                'footMetricDefinition': 'Referenced vertices with summed Foot/Toe/ToeEnd influence >=0.5; floor band1mm is a raw proximity measure, not approval',
                'contactMetricCaveat': 'World foot motion of an in-place clip is not an automatic stance-sliding failure; both authored intents are retained separately',
                'scope': 'Only four specified direction/phase cases and this offline mixer; no arbitrary transition or game-runtime claim',
                'noSourceMotionComparator': True, 'groundCorrectionApplied': False,
                'renderingAndDenseCollisionStatus': 'HELD_PENDING_CURRENT_RIG_CLEARANCE',
                'qualityApproval': 'NOT_APPROVED_BY_IMPLEMENTATION_OR_RAW_CAPTURE', 'cases': []}
    if not args.verify_only:
        for first, second in [('Walk', 'Run'), ('Run', 'Walk')]:
            for phase in [0., .5]:
                case_id = f'{first}_to_{second}_phase_{str(phase).replace(".", "_")}'
                row = capture_case(mixer, first, second, phase, times, floor, args.out/case_id, intent)
                row['directory'] = case_id
                manifest['cases'].append(row)
                print(json.dumps({'case': case_id, 'samples': row['sampleCount'],
                                  'minimumFloorRelativeY': row['rawMinimumFloorWitness']['minimumYRelativeToOriginalFloor'],
                                  'arrayBytes': row['arrayBytes']}), flush=True)
                (args.out/'manifest.partial.json').write_text(json.dumps(manifest, indent=2)+'\n')
    if sha(args.candidate) != frozen_hash or sha(args.source) != source_hash:
        raise ValueError('Input GLB changed during capture')
    manifest['inputHashesUnchanged'] = True
    manifest['status'] = 'IMPLEMENTATION_VERIFIED_ONLY' if args.verify_only else 'RAW_FOUR_CASE_CAPTURE_COMPLETE_REVIEW_HELD'
    (args.out/'manifest.json').write_text(json.dumps(manifest, indent=2, allow_nan=False)+'\n')


if __name__ == '__main__':
    main()
