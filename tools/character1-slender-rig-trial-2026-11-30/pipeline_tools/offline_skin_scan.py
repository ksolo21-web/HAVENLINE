#!/usr/bin/env python3
"""Read-only whole-skin numerical evidence; deliberately not a quality approval.

Samples every exported clip at >=120 Hz. Reports bind error, weights, original
coincident-point separation, edge strain, floor extrema and loop endpoints.
Collision, stance intent, finger anatomy and appearance still need reviewers.
"""
from __future__ import annotations

import argparse
import hashlib
import itertools
import json
import math
from pathlib import Path
import sys

import numpy as np

ROOT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT / 'deps'))
from render_glb import GLB


def digest(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def coincident_pairs(positions):
    _, inverse, counts = np.unique(positions, axis=0, return_inverse=True, return_counts=True)
    order = np.argsort(inverse, kind='stable')
    offsets = np.r_[0, np.cumsum(counts)]
    pairs = []
    for group in np.flatnonzero(counts > 1):
        pairs.extend(itertools.combinations(order[offsets[group]:offsets[group+1]], 2))
    return np.asarray(pairs, dtype=np.int64).reshape(-1, 2), int((counts > 1).sum())


def report_fingers(model, semantics, referenced):
    """Explicit map only: {fingers: {'left.thumb': [nodeName,...],...}}."""
    if not semantics or 'fingers' not in semantics:
        return {'status': 'UNTESTED_NO_EXPLICIT_ANATOMICAL_MAPPING', 'chains': []}
    names = {n.get('name'): i for i, n in enumerate(model.j['nodes']) if n.get('name')}
    parents = {c: i for i, n in enumerate(model.j['nodes']) for c in n.get('children', [])}
    skin_nodes = list(model.skin['joints'])
    rows = []
    for label, values in semantics['fingers'].items():
        nodes = [names[v] if isinstance(v, str) else int(v) for v in values]
        in_skin = all(n in skin_nodes for n in nodes)
        ordered = all(parents.get(b) == a for a, b in zip(nodes, nodes[1:]))
        weighted = []
        for node in nodes:
            if node not in skin_nodes:
                weighted.append(0)
            else:
                joint = skin_nodes.index(node)
                total = np.where(model.joints == joint, model.weights, 0).sum(1)
                weighted.append(int((total[referenced] > 1e-5).sum()))
        rows.append({'label': label, 'nodes': nodes,
                     'names': [model.j['nodes'][n].get('name') for n in nodes],
                     'inSkin': in_skin, 'directParentChain': ordered,
                     'verticesWithWeightAbove1eMinus5': weighted,
                     'structuralChainPresent': in_skin and ordered and len(nodes) >= 3})
    return {'status': 'EXPLICIT_MAP_STRUCTURAL_OBSERVATIONS_ONLY', 'chains': rows,
            'chainCount': len(rows), 'articulationAndAnatomyApproved': False}


def scan(source, candidate, output, rate=120, ground_y=None, semantics=None, required_clips=()):
    if rate < 120 or not math.isfinite(rate):
        raise ValueError('Sampling must be at least 120 Hz')
    source, candidate, output = Path(source).resolve(), Path(candidate).resolve(), Path(output).resolve()
    if source == candidate:
        raise ValueError('Expected a separate candidate copy')
    hashes = {'sourceSha256': digest(source), 'candidateSha256': digest(candidate)}
    source_model, model = GLB(source), GLB(candidate)
    if not model.skin:
        raise ValueError('Candidate has no skin')
    if model.pos.shape != source_model.pos.shape or not np.array_equal(model.pos, source_model.pos) or not np.array_equal(model.faces, source_model.faces):
        raise ValueError('This scan requires exact original vertex order and triangle indices')
    if not np.array_equal(model.norm, source_model.norm) or not np.array_equal(model.uv, source_model.uv):
        raise ValueError('Source normals or UVs changed')
    if not np.isfinite(model.weights).all() or (model.weights < 0).any():
        raise ValueError('Invalid weights')
    if model.joints.min() < 0 or model.joints.max() >= len(model.skin['joints']):
        raise ValueError('Joint index outside skin')
    sums = model.weights.sum(1)
    weight_error = float(np.max(np.abs(sums - 1)))
    if weight_error > 2e-6:
        raise ValueError(f'Weights do not sum to one: {weight_error}')
    rest, _ = source_model.pose()
    candidate_rest, _ = model.pose()
    faces = model.faces.astype(np.int64)
    referenced = np.unique(faces)
    all_bind_error = np.linalg.norm(candidate_rest - rest, axis=1)
    bind_error = all_bind_error[referenced]
    floor = float(rest[referenced, 1].min() if ground_y is None else ground_y)
    local_pairs, groups = coincident_pairs(source_model.pos[referenced])
    pairs = referenced[local_pairs]
    edges = np.unique(np.sort(np.concatenate([faces[:, [0, 1]], faces[:, [1, 2]], faces[:, [2, 0]]]), axis=1), axis=0)
    rest_lengths = np.linalg.norm(rest[edges[:, 1]] - rest[edges[:, 0]], axis=1)
    edge_mask = rest_lengths > 1e-8
    edges, rest_lengths = edges[edge_mask], rest_lengths[edge_mask]
    animations = model.j.get('animations', [])
    actual_names = [a.get('name', str(i)) for i, a in enumerate(animations)]
    missing_clips = [n for n in required_clips if n not in actual_names]
    joint_weight_totals = np.bincount(model.joints[referenced].reshape(-1), weights=model.weights[referenced].reshape(-1), minlength=len(model.skin['joints']))
    result = {**hashes, 'method': 'Actual exported GLB LINEAR/STEP TRS and four-influence linear-blend skinning',
              'rendererHelperSha256': digest(ROOT / 'deps/render_glb.py'),
              'qualityApproval': 'NOT_APPROVED_BY_NUMERICAL_SCAN',
              'vertexCount': len(rest), 'referencedVertexCount': len(referenced),
              'unreferencedAccessorRowsExcludedFromSurfaceMetrics': int(len(rest)-len(referenced)),
              'surfaceMetricScope': 'Every referenced vertex; retained but unreferenced original hand rows are excluded from visible-surface and finger-weight-coverage metrics.',
              'triangleCount': len(faces), 'edgeCount': len(edges),
              'jointCount': len(model.skin['joints']), 'weightSumMaxError': weight_error,
              'minimumWeight': float(model.weights.min()),
              'restWorldDisplacementMax': float(bind_error.max()),
              'restWorldDisplacementRms': float(np.sqrt(np.mean(bind_error**2))),
              'allAccessorRestWorldDisplacementMax': float(all_bind_error.max()),
              'groundPlaneY': floor, 'missingRequiredClips': missing_clips,
              'originalCoincidentPositionGroups': groups, 'originalCoincidentVertexPairs': len(pairs),
              'coincidentPointCaveat': 'Divergence is measured for all original exact coincidences; distinct overlapping surfaces are not automatically classified as tears.',
              'jointWeightTotals': [{'node': int(node), 'name': model.j['nodes'][node].get('name'),
                                     'sumAcrossReferencedVertices': float(joint_weight_totals[i])}
                                    for i, node in enumerate(model.skin['joints'])],
              'fingers': report_fingers(model, semantics, referenced), 'clips': [],
              'notTested': ['Full-surface self-intersection', 'Intended stance/foot sliding',
                            'Anatomical finger-axis correctness', 'Visual/PBR quality',
                            'Transition blends', 'Runtime integration', 'Mixamo retarget compatibility']}
    output.mkdir(parents=True, exist_ok=True)
    for ai, animation in enumerate(animations):
        name = actual_names[ai]
        duration = model.duration(ai)
        if duration <= 0:
            raise ValueError(f'Nonpositive clip duration: {name}')
        times = np.linspace(0, duration, max(2, math.ceil(duration * rate) + 1))
        record = {'name': name, 'duration': duration, 'samples': len(times),
                  'effectiveHz': (len(times) - 1) / duration,
                  'minimumSurfaceY': float('inf'), 'maximumCoincidentSeparation': 0.,
                  'maximumEdgeLengthRatio': 0., 'minimumEdgeLengthRatio': float('inf'),
                  'maximumVertexSpeed': 0., 'allPositionsFinite': True}
        frame_rows, first, previous, second, penultimate = [], None, None, None, None
        for k, t in enumerate(times):
            posed, normals = model.pose(ai, float(t))
            if not np.isfinite(posed).all() or not np.isfinite(normals).all():
                raise ValueError(f'Non-finite skin at {name} {t}')
            if first is None:
                first = posed.copy()
            if k == 1:
                second = posed.copy()
            if k == len(times) - 2:
                penultimate = posed.copy()
            low_vertex = int(referenced[np.argmin(posed[referenced, 1])])
            minimum = float(posed[low_vertex, 1])
            if minimum < record['minimumSurfaceY']:
                record.update(minimumSurfaceY=minimum, minimumSurfaceWitness={'time': float(t), 'vertex': low_vertex, 'position': posed[low_vertex].tolist()})
            seam = np.linalg.norm(posed[pairs[:, 0]] - posed[pairs[:, 1]], axis=1) if len(pairs) else np.zeros(1)
            seam_index = int(np.argmax(seam))
            if float(seam[seam_index]) > record['maximumCoincidentSeparation']:
                record.update(maximumCoincidentSeparation=float(seam[seam_index]),
                              coincidenceWitness={'time': float(t), 'vertices': pairs[seam_index].tolist()})
            ratios = np.linalg.norm(posed[edges[:, 1]] - posed[edges[:, 0]], axis=1) / rest_lengths
            max_edge, min_edge = int(np.argmax(ratios)), int(np.argmin(ratios))
            if float(ratios[max_edge]) > record['maximumEdgeLengthRatio']:
                record.update(maximumEdgeLengthRatio=float(ratios[max_edge]),
                              maximumEdgeWitness={'time': float(t), 'vertices': edges[max_edge].tolist(), 'restLength': float(rest_lengths[max_edge])})
            if float(ratios[min_edge]) < record['minimumEdgeLengthRatio']:
                record.update(minimumEdgeLengthRatio=float(ratios[min_edge]),
                              minimumEdgeWitness={'time': float(t), 'vertices': edges[min_edge].tolist(), 'restLength': float(rest_lengths[min_edge])})
            if previous is not None:
                speed = np.linalg.norm(posed[referenced] - previous[referenced], axis=1) / (times[k] - times[k-1])
                fast_local = int(np.argmax(speed))
                if float(speed[fast_local]) > record['maximumVertexSpeed']:
                    record.update(maximumVertexSpeed=float(speed[fast_local]), maximumSpeedWitness={'time': float(t), 'vertex': int(referenced[fast_local])})
            frame_rows.append({'time': float(t), 'minimumY': minimum, 'maximumY': float(posed[referenced, 1].max()),
                               'minimumYRelativeToFloor': minimum - floor,
                               'maximumCoincidentSeparation': float(seam.max()),
                               'maximumEdgeRatio': float(ratios.max()), 'minimumEdgeRatio': float(ratios.min())})
            previous = posed
        end_delta = np.linalg.norm(previous[referenced] - first[referenced], axis=1)
        dt = times[1] - times[0]
        velocity_jump = np.linalg.norm((second[referenced]-first[referenced])/dt - (previous[referenced]-penultimate[referenced])/dt, axis=1)
        record.update(minimumSurfaceYRelativeToFloor=record['minimumSurfaceY'] - floor,
                      loopEndpointMaxDisplacement=float(end_delta.max()),
                      loopEndpointRmsDisplacement=float(np.sqrt(np.mean(end_delta**2))),
                      loopOneSidedVelocityDifferenceMax=float(velocity_jump.max()),
                      loopVelocityCaveat='One-sided finite differences at the stated sample rate, not an exact derivative or a pass threshold.',
                      frames=frame_rows)
        result['clips'].append(record)
        print(json.dumps({key: record[key] for key in ['name', 'samples', 'effectiveHz', 'minimumSurfaceYRelativeToFloor', 'maximumCoincidentSeparation', 'maximumEdgeLengthRatio', 'minimumEdgeLengthRatio', 'loopEndpointMaxDisplacement']}), flush=True)
        (output / 'whole-skin-scan.partial.json').write_text(json.dumps(result, indent=2, allow_nan=False) + '\n')
    result['inputHashesUnchanged'] = hashes == {'sourceSha256': digest(source), 'candidateSha256': digest(candidate)}
    result['structuralAndFiniteDataPass'] = result['inputHashesUnchanged'] and not missing_clips and float(bind_error.max()) < 1e-5
    (output / 'whole-skin-scan.json').write_text(json.dumps(result, indent=2, allow_nan=False) + '\n')
    return result


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('source', type=Path)
    p.add_argument('candidate', type=Path)
    p.add_argument('--out', type=Path, required=True)
    p.add_argument('--rate', type=float, default=120)
    p.add_argument('--ground-y', type=float)
    p.add_argument('--semantics', type=Path)
    p.add_argument('--require-clips', nargs='*', default=[])
    a = p.parse_args()
    semantics = json.loads(a.semantics.read_text()) if a.semantics else None
    result = scan(a.source, a.candidate, a.out, a.rate, a.ground_y, semantics, a.require_clips)
    raise SystemExit(0 if result['structuralAndFiniteDataPass'] else 1)


if __name__ == '__main__':
    main()
