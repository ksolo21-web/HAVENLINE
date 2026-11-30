#!/usr/bin/env python3
"""Builder diagnostic: frozen C Walk surfaces, full mesh, no candidate edits.

Triangle contacts are screened with the previously validated conservative
float64 AABB + bidirectional narrow phase, including coplanar clipping. The
finite-face normal witness below is local geometric context, not global
penetration depth or a volumetric collision solution.
"""
from pathlib import Path
import collections
import gzip
import hashlib
import json
import sys
import time

import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
sys.path.insert(0, str(ROOT/'pipeline_tools/deps'))
sys.path.insert(0, str(ROOT/'recovered_checkpoint/pipeline_tools'))
from render_glb import GLB
import full_surface_delta_scan as C
import conservative_aabb

RIG_HASH = '52898b634f51a273c98962fef30e7dfc6099b4b64e40ce1ab7eb697cd67bc838'
CASES = [(.3, 'a79a738ecbdc1b5a90c48fb63c1e44ca6348bb31a03e7590e4a6c7af44d60a6f'),
         (.72, '84a8ad6acf321d7671be726d4ec913f57ff79fc2eee2625511d5ec95ef40889b')]
OUT = HERE/'C_walk_collision'


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def write(path, value):
    path.write_text(json.dumps(value, indent=2, allow_nan=False)+'\n')


def finite_face_normal_witness(a, b):
    """Clip projected A to B's finite footprint, keeping actual A barycentrics.

    The extrema are exact for this pair's linear triangular geometry. They do
    not search for nearer neighboring surfaces or establish a closed interior.
    """
    normal = np.cross(b[1]-b[0], b[2]-b[0])
    size = np.linalg.norm(normal)
    if size <= 1e-14:
        return {'unclassified': 'degenerate finite triangle'}
    normal /= size
    distances = (a-b[0])@normal
    projected = a-distances[:, None]*normal
    bb = np.array([C.barycentric(p, b) for p in projected])
    polygon = [(np.eye(3)[i].copy(), bb[i].copy()) for i in range(3)]
    for coordinate in range(3):
        if not polygon:
            break
        result = []
        previous = polygon[-1]
        dp = previous[1][coordinate]
        for current in polygon:
            dc = current[1][coordinate]
            if (dc >= 0) != (dp >= 0) and abs(dp-dc) > 1e-30:
                alpha = dp/(dp-dc)
                result.append(tuple(p+alpha*(q-p) for p, q in zip(previous, current)))
            if dc >= 0:
                result.append(current)
            previous, dp = current, dc
        polygon = result
    if not polygon:
        return {'finite_projection_overlap': False}
    values = []
    for ba, bbc in polygon:
        point = ba@a
        d = float((point-b[0])@normal)
        projection = point-d*normal
        assert np.linalg.norm(projection-bbc@b) < 1e-9
        assert ba.min() >= -1e-9 and bbc.min() >= -1e-9
        values.append({'signed_normal_distance_m': d,
                       'a_surface_point_m': point.tolist(),
                       'b_plane_projection_in_triangle_m': projection.tolist(),
                       'a_barycentric': ba.tolist(), 'b_barycentric': bbc.tolist()})
    return {'finite_projection_overlap': True, 'b_oriented_normal': normal.tolist(),
            'minimum': min(values, key=lambda x: x['signed_normal_distance_m']),
            'maximum': max(values, key=lambda x: x['signed_normal_distance_m'])}


def local_witness_checks():
    b = np.array([[0., 0, 0], [1., 0, 0], [0., 1, 0]])
    a = np.array([[.2, .2, -.03], [.3, .2, .01], [.2, .3, .02]])
    result = finite_face_normal_witness(a, b)
    assert abs(result['minimum']['signed_normal_distance_m']+.03) < 1e-12
    assert abs(result['maximum']['signed_normal_distance_m']-.02) < 1e-12
    outside = a.copy(); outside[:, 0] += 4
    assert finite_face_normal_witness(outside, b)['finite_projection_overlap'] is False
    clipped = np.array([[-1., .2, -.1], [.5, .2, .05], [.5, .5, .05]])
    result = finite_face_normal_witness(clipped, b)
    assert abs(result['minimum']['signed_normal_distance_m']) < 1e-12
    return {'inside_extrema': 'PASS', 'outside_finite_face_rejected': 'PASS',
            'clipped_extrema': 'PASS'}


def main():
    OUT.mkdir(exist_ok=True)
    rig = ROOT/'local_rig/character1-slender-rig-v05.glb'
    assert sha(rig) == RIG_HASH
    model = GLB(rig)
    faces = model.faces
    weights = np.load(HERE/'C_virtual_weight_field.npz')
    assert sha(HERE/'C_virtual_weight_field.npz') == '96507fccf18c3ac537b051a07199f5bb42524c7463bee534845cd23b3a3cd141'
    mapping = weights['original_to_unique']
    affected_vertices = np.zeros(len(model.pos), bool)
    valid = mapping >= 0
    affected_vertices[valid] = weights['free_mask'][mapping[valid]]
    affected_faces = affected_vertices[faces].any(1)
    all_faces = np.ones(len(faces), bool)
    garments = np.load(ROOT/'evidence/garment_fit/garment-mask-v01.npz')
    original_control = np.zeros(len(model.pos))
    original_control[valid] = garments['control_weight'][mapping[valid]]
    centroid = model.pos[faces].mean(1)
    colors = np.zeros((len(model.pos), 3))
    colors[valid] = garments['sampled_rgb'][mapping[valid]]
    rest = model.pose()[0]
    clip = next(i for i, a in enumerate(model.j['animations']) if a['name'] == 'Walk')
    previous_dir = ROOT/'critic_evidence/rig_v05/collision_quick_with_transitions'
    previous_summary = json.loads((previous_dir/'summary.json').read_text())
    assert previous_summary['candidate_sha256'] == RIG_HASH
    validation = {'collision_kernel': C.synthetic_checks(),
                  'finite_face_context': local_witness_checks()}
    write(OUT/'algorithm-validation.json', validation)
    summary = {'kind': 'FROZEN_VIRTUAL_PROPOSAL_NOT_EXPORTED_RIG', 'approval': False,
               'source_rig_sha256': RIG_HASH,
               'scope': 'Every triangle against the full character at exactly two Walk poses; not continuous-time clearance.',
               'method': 'Conservative float64 AABB; both edge directions; coplanar clipping; only actual shared boundary contacts excluded.',
               'depth_limit': 'Finite-face normal witnesses measure signed local triangle projection offsets. They are not minimum separation, volumetric penetration, or intersection-segment length.',
               'poses': []}

    def describe(event, vertices):
        fa, fb = event['face_a'], event['face_b']
        a, b = vertices[faces[fa]], vertices[faces[fb]]
        return {**event,
                'a_source_positions': model.pos[faces[fa]].tolist(),
                'b_source_positions': model.pos[faces[fb]].tolist(),
                'a_source_centroid': centroid[fa].tolist(),
                'b_source_centroid': centroid[fb].tolist(),
                'a_control_weights': original_control[faces[fa]].tolist(),
                'b_control_weights': original_control[faces[fb]].tolist(),
                'a_mean_source_color': colors[faces[fa]].mean(0).tolist(),
                'b_mean_source_color': colors[faces[fb]].mean(0).tolist(),
                'a_posed_positions': a.tolist(), 'b_posed_positions': b.tolist(),
                'source_centroid_distance_m': float(np.linalg.norm(centroid[fa]-centroid[fb])),
                'shared_source_positions': int(sum(np.min(np.linalg.norm(model.pos[faces[fb]]-p, axis=1)) < 1e-8 for p in model.pos[faces[fa]])),
                'finite_a_to_b': finite_face_normal_witness(a, b),
                'finite_b_to_a': finite_face_normal_witness(b, a)}

    for sample, expected in CASES:
        start = time.monotonic()
        path = HERE/f'C_Walk_{sample:.3f}_surface.npz'
        assert sha(path) == expected
        data = np.load(path)
        vertices = data['positions']
        assert np.array_equal(data['faces'], faces)
        actual = model.pose(clip, sample)[0]
        max_outside_error = float(np.max(np.abs(vertices[~affected_vertices]-actual[~affected_vertices])))
        assert max_outside_error < 1e-12
        pairs = conservative_aabb.proposals(vertices, faces, all_faces, eps=C.EPS)
        print(json.dumps({'started': sample, 'broadphase_pairs': len(pairs)}), flush=True)
        events, stats = {}, {}
        for offset in range(0, len(pairs), 30000):
            found, counts = C.narrow(vertices, faces, pairs[offset:offset+30000], affected_faces)
            events.update(found)
            for key, value in counts.items():
                stats[key] = stats.get(key, 0)+int(value)
        with gzip.open(OUT/f'C_Walk_{sample:.3f}_events.json.gz', 'wt') as stream:
            json.dump(list(events.values()), stream)
        scope = {k: e for k, e in events.items() if affected_faces[k[0]] or affected_faces[k[1]]}
        with gzip.open(previous_dir/f'Walk-{sample:.6f}-events.json.gz', 'rt') as stream:
            previous = {(e['face_a'], e['face_b']): e for e in json.load(stream)}
        old_scope = {k: e for k, e in previous.items() if affected_faces[k[0]] or affected_faces[k[1]]}
        candidate_pairs = np.array(list(scope), dtype=np.int64).reshape(-1, 2)
        rest_events, _ = C.narrow(rest, faces, candidate_pairs, affected_faces) if len(candidate_pairs) else ({}, {})
        new = {k: e for k, e in scope.items() if k not in old_scope}
        shared = [e['intersection_length_m']-old_scope[k]['intersection_length_m'] for k, e in scope.items() if k in old_scope]
        ranked = sorted(scope.values(), key=lambda e: (e['coplanar_overlap_area_m2'], e['intersection_length_m']), reverse=True)
        top = [describe(e, vertices) for e in ranked[:30]]
        report = {'time_s': sample, 'virtual_npz_sha256': expected,
                  'vertices': len(vertices), 'triangles': len(faces),
                  'affected_triangles': int(affected_faces.sum()),
                  'outside_region_max_pose_error_m': max_outside_error,
                  'stats': stats, 'whole_mesh_event_count': len(events),
                  'affected_region_event_count': len(scope), 'same_scope_v05_count': len(old_scope),
                  'new_pair_ids_vs_v05': len(new), 'candidate_pairs_also_at_rest': len(rest_events),
                  'maximum_existing_pair_segment_change_m': max(shared, default=0),
                  'affected_region_event_kinds': dict(collections.Counter(e['kind'] for e in scope.values())),
                  'top_affected_witnesses': top,
                  'elapsed_s': time.monotonic()-start}
        write(OUT/f'C_Walk_{sample:.3f}_report.json', report)
        row = {k: v for k, v in report.items() if k != 'top_affected_witnesses'}
        summary['poses'].append(row)
        write(OUT/'summary.json', summary)
        print(json.dumps(row), flush=True)
    assert sha(rig) == RIG_HASH
    summary['frozen_glb_unchanged'] = True
    write(OUT/'summary.json', summary)


if __name__ == '__main__':
    main()
