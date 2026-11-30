#!/usr/bin/env python3
"""Cap-only posed curvature study; no rig export or production packing claim.

Conforming rest-space samples retain exact external boundary edges. New samples
are skinned with the full barycentrically interpolated field, without truncation.
A separate posed rounding moves only cap interiors toward the cut-slot void.
"""
import os
for key in ('OPENBLAS_NUM_THREADS', 'OMP_NUM_THREADS', 'MKL_NUM_THREADS'):
    os.environ[key] = '1'
from pathlib import Path
from types import SimpleNamespace
import argparse
import hashlib
import json
import math
import sys

import numpy as np
from scipy.spatial import Delaunay

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT / 'pipeline_tools'), str(ROOT / 'pipeline_tools/deps')]
from render_glb import GLB
from verify_repaired_hand_topology import topology


def sha(p):
    return hashlib.sha256(Path(p).read_bytes()).hexdigest()


def desc(p):
    return {'path': str(Path(p).resolve().relative_to(ROOT)), 'sha256': sha(p)}


def unit(a):
    length = np.linalg.norm(a, axis=-1, keepdims=True)
    if np.any(length < 1e-15):
        raise ValueError('Undefined direction in posed cap construction')
    return a / length


def write(p, v):
    Path(p).write_text(json.dumps(v, indent=2, allow_nan=False) + '\n')


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--out', type=Path, required=True)
    ap.add_argument('--interior-spacing', type=float, default=.002)
    ap.add_argument('--radius', type=float, default=.00075)
    args = ap.parse_args()
    if args.out.exists():
        raise FileExistsError('Use a new immutable diagnostic folder')
    assert .0005 <= args.radius <= .001
    normal_path = ROOT / 'evidence/rig_v07/cap_normal_repair/v02/cap-normal-trial.glb'
    planar_path = ROOT / 'evidence/rig_v07/cap_uv_repair/v02/cap-uv-trial.glb'
    patch_path = ROOT / 'local_rig/hand_repair_append_arrays_v02.npz'
    uv_report_path = ROOT / 'evidence/rig_v07/cap_uv_repair/v02/report.json'
    requests_path = ROOT / 'evidence/rig_v07/cap_uv_repair/v02/native_pbr/requests.json'
    assert sha(normal_path) == '415741740b4dc3e89bf99afe95338777eef3afb257b9b836aae32fce0d172c3f'
    assert sha(planar_path) == 'f7816e3e6a611b7ba46518b8d93d74939781ae3147d58767f97dedd3952023a5'
    inputs = [normal_path, planar_path, patch_path, uv_report_path, requests_path,
              Path(__file__), ROOT / 'pipeline_tools/deps/render_glb.py']
    before = [desc(p) for p in inputs]
    model, planar = GLB(normal_path), GLB(planar_path)
    for key in ['pos', 'uv', 'faces', 'joints', 'weights', 'ibm']:
        assert np.array_equal(getattr(model, key), getattr(planar, key))
    args.out.mkdir(parents=True)
    with np.load(patch_path, allow_pickle=False) as z:
        cap_ids = len(model.faces) - len(z['new_faces']) + np.flatnonzero(z['new_face_is_inner_wall'])
    caps = model.faces[cap_ids]
    cap_rows = np.unique(caps)
    cap_mask = np.zeros(len(model.faces), bool)
    cap_mask[cap_ids] = True
    noncap_rows = np.unique(model.faces[~cap_mask])
    assert len(caps) == 1271 and len(cap_rows) == 1390
    assert not np.intersect1d(cap_rows, noncap_rows).size
    slot_records = json.loads(uv_report_path.read_text())['slots']
    row_slot = np.full(len(model.pos), -1, int)
    for si, slot in enumerate(slot_records):
        row_slot[slot['rows']] = si
    assert np.all(row_slot[caps] == row_slot[caps[:, :1]])

    cap_points, cap_inverse = np.unique(model.pos[cap_rows], axis=0, return_inverse=True)
    representatives = np.array([cap_rows[np.flatnonzero(cap_inverse == i)[0]] for i in range(len(cap_points))])
    for attr in ['pos', 'norm', 'uv', 'joints', 'weights']:
        values = getattr(model, attr)
        assert np.array_equal(values[cap_rows], values[representatives[cap_inverse]])
    weld = np.full(len(model.pos), -1, int)
    weld[cap_rows] = cap_inverse
    wf = weld[caps]
    edges, edge_counts = np.unique(np.sort(np.concatenate((wf[:, [0, 1]], wf[:, [1, 2]], wf[:, [2, 0]])), axis=1),
                                  axis=0, return_counts=True)
    assert not np.any(edge_counts > 2)
    boundary_edges = edges[edge_counts == 1]
    boundary_keys = {tuple(e) for e in boundary_edges.tolist()}
    boundary_nodes = set(boundary_edges.ravel().tolist())
    boundary_rows = cap_rows[np.isin(cap_inverse, list(boundary_nodes))]
    boundary_original_edges = representatives[boundary_edges]
    clip = next(i for i, a in enumerate(model.j['animations']) if a['name'] == 'FingerProbe')
    time = 7.1
    posed, posed_normals = model.pose(clip, time)
    worlds = model.globals(clip, time)
    mats = worlds[model.skin['joints']] @ model.ibm
    gram = np.einsum('nji,njk->nik', mats[:, :3, :3], mats[:, :3, :3])
    isotropic = np.trace(gram, axis1=1, axis2=2)[:, None, None] / 3 * np.eye(3)
    inverse_branch = bool(np.max(np.abs(gram - isotropic)) > 1e-5)
    count = len(model.pos)
    rest = [x.astype(float) for x in model.pos]
    positions = [x.copy() for x in posed]
    uv = [x.copy() for x in model.uv]
    # Planar pre-normal-trial field supplies the physical outward slot direction.
    blend_original = np.einsum('vk,vkij->vij', model.weights, mats[model.joints])
    ln = blend_original[:, :3, :3]
    if inverse_branch:
        ln = np.linalg.inv(ln).transpose(0, 2, 1)
    outward = [x for x in unit(np.einsum('vij,vj->vi', ln, planar.norm))]
    parents = []
    barycentrics = []
    latent_counts = []
    new_slots = []
    refinements = []
    edge_cache = {}
    bands = args.radius * (1 - np.cos(np.arange(1, 7) * np.pi / 12))

    def add(parent, bary):
        tri = model.faces[parent]
        p = bary @ model.pos[tri].astype(float)
        coeff = bary[:, None] * model.weights[tri].astype(float)
        b = np.einsum('ij,ijkl->kl', coeff, mats[model.joints[tri]])
        out_p = b[:3, :3] @ p + b[:3, 3]
        n = bary @ planar.norm[tri].astype(float)
        linear = b[:3, :3]
        if inverse_branch:
            linear = np.linalg.inv(linear).T
        direction = unit((linear @ n)[None])[0]
        dense = np.zeros(len(model.skin['joints']))
        np.add.at(dense, model.joints[tri].ravel(), coeff.ravel())
        row = len(rest)
        rest.append(p)
        positions.append(out_p)
        uv.append((bary @ model.uv[tri].astype(float)).astype(np.float32))
        outward.append(direction)
        parents.append(parent)
        barycentrics.append(bary.copy())
        latent_counts.append(int(np.count_nonzero(dense > 0)))
        new_slots.append(int(row_slot[tri[0]]))
        return row

    new_faces, ancestors = [], []
    for fi, (parent, face) in enumerate(zip(cap_ids, caps)):
        parent = int(parent)
        tri = model.pos[face].astype(float)
        local_rows = list(map(int, face))
        bary_list = [np.eye(3)[i] for i in range(3)]
        known = {tuple(x) for x in bary_list}

        def insert(bary, row=None):
            key = tuple(np.round(bary, 13))
            if key in known:
                return
            known.add(key)
            local_rows.append(add(parent, bary) if row is None else row)
            bary_list.append(bary)

        for e in range(3):
            a, b = e, (e + 1) % 3
            wa, wb = int(weld[face[a]]), int(weld[face[b]])
            key = tuple(sorted((wa, wb)))
            if key in boundary_keys:
                continue
            length = float(np.linalg.norm(tri[b] - tri[a]))
            if key not in edge_cache:
                fractions = list(np.arange(1, math.ceil(length / args.interior_spacing)) / math.ceil(length / args.interior_spacing))
                if length > args.radius * 2:
                    for d in bands:
                        if key[0] in boundary_nodes:
                            fractions.append(float(d / length))
                        if key[1] in boundary_nodes:
                            fractions.append(float(1 - d / length))
                fractions = sorted(set(round(x, 14) for x in fractions if 1e-12 < x < 1 - 1e-12))
                generated = []
                for canonical_t in fractions:
                    t = canonical_t if wa < wb else 1 - canonical_t
                    bary = np.zeros(3); bary[a] = 1 - t; bary[b] = t
                    generated.append((canonical_t, add(parent, bary)))
                edge_cache[key] = generated
            for canonical_t, row in edge_cache[key]:
                t = canonical_t if wa < wb else 1 - canonical_t
                bary = np.zeros(3); bary[a] = 1 - t; bary[b] = t
                insert(bary, row)

        # A uniform interior lattice gives genuine thickness-direction samples.
        lengths = np.linalg.norm(np.roll(tri, -1, axis=0) - tri, axis=1)
        longest = int(np.argmax(lengths))
        axis = unit((tri[(longest + 1) % 3] - tri[longest])[None])[0]
        normal = unit(np.cross(tri[1] - tri[0], tri[2] - tri[0])[None])[0]
        across = np.cross(normal, axis)
        xy = np.stack(((tri - tri[0]) @ axis, (tri - tri[0]) @ across), axis=1)
        matrix = np.stack((xy[1], xy[2]), axis=1)
        for x in np.arange(xy[:, 0].min() + args.interior_spacing / 2, xy[:, 0].max(), args.interior_spacing):
            for y in np.arange(xy[:, 1].min() + args.interior_spacing / 2, xy[:, 1].max(), args.interior_spacing):
                b, c = np.linalg.solve(matrix, [x, y])
                bary = np.array([1 - b - c, b, c])
                if bary.min() > 1e-8:
                    insert(bary)
        insert(np.full(3, 1 / 3))
        # Interior bands parallel to each fixed outer boundary sample the small
        # quarter-circle transition without splitting the old boundary edge.
        twice_area = np.linalg.norm(np.cross(tri[1] - tri[0], tri[2] - tri[0]))
        for e in range(3):
            a, b, c = e, (e + 1) % 3, (e + 2) % 3
            if tuple(sorted((int(weld[face[a]]), int(weld[face[b]])))) not in boundary_keys:
                continue
            length = float(np.linalg.norm(tri[b] - tri[a]))
            altitude = twice_area / length
            n = max(1, math.ceil(length / args.interior_spacing))
            for distance in bands:
                s = float(distance / altitude)
                if s >= .9:
                    continue
                for k in range(n):
                    t = (k + .5) / n
                    bary = np.zeros(3)
                    bary[a], bary[b], bary[c] = (1 - s) * (1 - t), (1 - s) * t, s
                    insert(bary)
        bary_array = np.asarray(bary_list)
        # Triangulate in the actual rest-plane metric. Barycentric coordinates
        # alone distort long, narrow wall facets and can retain long Y chords.
        triangulation = Delaunay((bary_array @ xy) / lengths[longest])
        assert len(np.unique(triangulation.simplices)) == len(bary_array)
        children = triangulation.simplices.copy()
        cross = np.cross(bary_array[children[:, 1], 1:] - bary_array[children[:, 0], 1:],
                         bary_array[children[:, 2], 1:] - bary_array[children[:, 0], 1:])
        assert np.all(cross != 0)
        negative = cross < 0
        children[negative] = children[negative][:, [0, 2, 1]]
        mapped = np.asarray(local_rows, np.uint32)[children]
        new_faces.extend(mapped.tolist())
        ancestors.extend([parent] * len(mapped))
        if fi % 200 == 0:
            print(json.dumps({'stage': 'refine', 'source_cap_faces': fi + 1, 'required': len(caps),
                              'new_rows': len(rest) - count, 'new_cap_faces': len(new_faces)}), flush=True)
    rest = np.asarray(rest)
    refined_positions = np.asarray(positions)
    uvs = np.asarray(uv, np.float32)
    directions = np.asarray(outward)
    appended_parents = np.asarray(parents, np.int64)
    appended_bary = np.asarray(barycentrics)
    refined_caps = np.asarray(new_faces, model.faces.dtype)
    faces = np.vstack((model.faces[~cap_mask], refined_caps))
    after_cap_mask = np.zeros(len(faces), bool); after_cap_mask[len(model.faces) - len(caps):] = True
    ancestry = np.concatenate((np.flatnonzero(~cap_mask), np.asarray(ancestors, np.int64)))
    all_slots = np.concatenate((row_slot, np.asarray(new_slots, int)))
    cap_after_rows = np.unique(refined_caps)
    rounded = refined_positions.copy()
    boundary_vertex_mask = np.zeros(len(rest), bool); boundary_vertex_mask[boundary_rows] = True
    distance_to_boundary = np.full(len(rest), np.inf)
    for si in range(len(slot_records)):
        local_boundary_edges = boundary_original_edges[row_slot[boundary_original_edges[:, 0]] == si]
        aa, bb = refined_positions[local_boundary_edges[:, 0]], refined_positions[local_boundary_edges[:, 1]]
        delta = bb - aa
        denominator = np.einsum('ij,ij->i', delta, delta)
        candidates = cap_after_rows[all_slots[cap_after_rows] == si]
        for first in range(0, len(candidates), 256):
            selected = candidates[first:first + 256]
            rel = refined_positions[selected, None] - aa[None]
            t = np.clip(np.einsum('ijk,jk->ij', rel, delta) / denominator, 0, 1)
            q = aa[None] + t[:, :, None] * delta[None]
            distance_to_boundary[selected] = np.linalg.norm(refined_positions[selected, None] - q, axis=2).min(axis=1)
    distance_to_boundary[boundary_rows] = 0
    d = distance_to_boundary[cap_after_rows]
    r = args.radius
    distance_limited = np.minimum(d, r)
    amount = np.sqrt(np.maximum(0, 2 * r * distance_limited - distance_limited ** 2))
    rounded[cap_after_rows] += amount[:, None] * directions[cap_after_rows]
    rounded[boundary_rows] = posed[boundary_rows]

    def normals_for(p):
        n = np.zeros_like(p)
        n[:count] = posed_normals
        tr = p[refined_caps]
        cross = np.cross(tr[:, 1] - tr[:, 0], tr[:, 2] - tr[:, 0])
        sums = np.zeros_like(p)
        for c in range(3):
            np.add.at(sums, refined_caps[:, c], cross)
        interior = cap_after_rows[~boundary_vertex_mask[cap_after_rows]]
        n[interior] = unit(sums[interior])
        assert np.all(np.isfinite(n))
        return n

    control_normals = normals_for(refined_positions)
    rounded_normals = normals_for(rounded)
    for p, n in [(refined_positions, control_normals), (rounded, rounded_normals)]:
        assert np.array_equal(p[noncap_rows], posed[noncap_rows])
        assert np.array_equal(n[noncap_rows], posed_normals[noncap_rows])
        assert np.array_equal(p[boundary_rows], posed[boundary_rows])
    assert np.array_equal(uvs[:count], model.uv)
    assert faces[~after_cap_mask].tobytes() == model.faces[~cap_mask].tobytes()
    expected_rest = np.einsum('ij,ijk->ik', appended_bary, model.pos[model.faces[appended_parents]].astype(float))
    expected_uv = np.einsum('ij,ijk->ik', appended_bary, model.uv[model.faces[appended_parents]].astype(float))
    assert np.max(np.abs(rest[count:] - expected_rest)) < 1e-12
    assert np.max(np.abs(uvs[count:].astype(float) - expected_uv)) < 6e-8
    posed_linear = np.einsum('ij,ijk->ik', appended_bary, posed[model.faces[appended_parents]])
    curvature_delta = np.linalg.norm(refined_positions[count:] - posed_linear, axis=1)
    before_top = topology(SimpleNamespace(pos=posed, faces=model.faces))
    control_top = topology(SimpleNamespace(pos=refined_positions, faces=faces))
    rounded_top = topology(SimpleNamespace(pos=rounded, faces=faces))
    top_keys = ['boundaryEdges', 'nonManifoldEdges', 'twoFaceEdgesWithInconsistentOrientation',
                'collapsedTriangles', 'duplicateGeometricTriangleExcess']
    assert all(control_top[k] == before_top[k] == rounded_top[k] == 0 for k in top_keys)
    assert before_top['eulerCharacteristic'] == control_top['eulerCharacteristic'] == rounded_top['eulerCharacteristic']
    # Preserve actual full arrays, not only edited vertices, so native rendering
    # and the independent clearance audit consume identical posed geometry.
    np.savez_compressed(args.out / 'coarse_baseline.npz', positions=posed, normals=posed_normals,
                        uvs=model.uv, faces=model.faces, cap_face_mask=cap_mask,
                        ancestor_faces=np.arange(len(model.faces), dtype=np.int64))
    np.savez_compressed(args.out / 'rest_refined_zero_bevel.npz', positions=refined_positions,
                        normals=control_normals, uvs=uvs, faces=faces,
                        cap_face_mask=after_cap_mask, ancestor_faces=ancestry)
    np.savez_compressed(args.out / 'rest_refined_round_0p75mm.npz', positions=rounded,
                        normals=rounded_normals, uvs=uvs, faces=faces,
                        cap_face_mask=after_cap_mask, ancestor_faces=ancestry)
    np.savez_compressed(args.out / 'construction_provenance.npz', rest_positions=rest,
                        appended_parent_faces=appended_parents, appended_barycentric=appended_bary,
                        appended_positive_joint_counts=np.asarray(latent_counts, np.int16),
                        original_cap_face_ids=cap_ids, retained_original_face_ids=np.flatnonzero(~cap_mask),
                        refined_cap_ancestor_faces=np.asarray(ancestors, np.int64),
                        original_boundary_edges=boundary_original_edges, original_boundary_rows=boundary_rows,
                        slot_index_per_row=all_slots, posed_outward_directions=directions,
                        posed_distance_to_boundary=distance_to_boundary,
                        rounding_amount_per_cap_row=amount, refined_cap_rows=cap_after_rows)
    checks = {'all_noncap_posed_positions_normals_exact': True, 'all_original_uv_rows_byte_exact': True,
              'all_noncap_faces_in_original_order_byte_exact': True,
              'all_original_boundary_rows_fixed': True,
              'only_authored_cap_faces_deleted_or_added': True,
              'no_boundary_nonmanifold_orientation_collapsed_or_duplicate_topology_defect': True,
              'euler_characteristic_preserved': True,
              'no_skin_weight_mass_truncated': True,
              'maximum_rounding_displacement_within_radius': bool(np.max(np.linalg.norm(rounded - refined_positions, axis=1)) <= r + 1e-14)}
    assert all(checks.values())
    assert before == [desc(p) for p in inputs]
    report = {'status': 'POSED_ONLY_CURVATURE_DIAGNOSTIC_NOT_AN_EXPORTABLE_RIG_OR_APPROVAL',
              'inputs': before, 'clip': 'FingerProbe', 'seconds': time,
              'original_rows': count, 'added_interior_rows': len(rest) - count,
              'original_cap_faces': len(caps), 'refined_cap_faces': len(refined_caps),
              'retained_noncap_faces': int((~cap_mask).sum()),
              'original_fixed_boundary_rows': len(boundary_rows),
              'source_interior_spacing_m': args.interior_spacing, 'posed_rounding_radius_m': r,
              'boundary_band_distances_m': bands.tolist(),
              'source_thickness_y_spans_before_quantiles': np.quantile(np.ptp(model.pos[caps][:, :, 1], axis=1), [0, .5, .9, .99, 1]).tolist(),
              'source_thickness_y_spans_after_quantiles': np.quantile(np.ptp(rest[refined_caps][:, :, 1], axis=1), [0, .5, .9, .99, 1]).tolist(),
              'rest_refinement_lbs_vs_barycentric_posed_triangle_delta_m_quantiles': np.quantile(curvature_delta, [0, .5, .9, .99, 1]).tolist(),
              'new_points_requiring_more_than_four_joint_coefficients': int(np.count_nonzero(np.asarray(latent_counts) > 4)),
              'maximum_positive_joint_coefficients': max(latent_counts),
              'maximum_rounding_displacement_m': float(np.max(np.linalg.norm(rounded - refined_positions, axis=1))),
              'minimum_appended_rest_barycentric_coefficient': float(appended_bary.min()),
              'topology': {'coarse': before_top, 'refined_zero': control_top, 'rounded': rounded_top},
              'checks': checks, 'inputs_unchanged': True,
              'normal_construction': 'All original boundary cap normals retain the posed normal-v02 field. Added/interior cap normals are area-weighted geometric normals on each actual output. All noncap normals are exact. Thus zero-vs-rounded uses a common normal construction, not a claim of isolated position-only shading.',
              'rounding_construction': 'Only cap interiors move along the original planar cap normal transformed through the same full LBS field. Distance d is to the fixed posed cap boundary segments; displacement is sqrt(2*r*d-d*d) for d<r and r otherwise. Boundary rows stay exact. This bulges toward the cut void without widening the original cut boundary.',
              'outputs': [desc(args.out / f) for f in ['coarse_baseline.npz', 'rest_refined_zero_bevel.npz',
                          'rest_refined_round_0p75mm.npz', 'construction_provenance.npz']],
              'limits': ['Single posed diagnostic only; no production skin packing, rest-rig export, or full-motion claim.',
                         'Actual cap-vs-wholemesh clearance and native appearance remain pending.',
                         'Refinement samples full interpolated skin coefficients; fifth influences are retained, not discarded.',
                         'All original outer-cut edges are fixed; no noncap face is subdivided or moved.'],
              'quality_approval': 'NOT_PROVIDED'}
    write(args.out / 'construction-report.json', report)
    print(json.dumps({'stage': 'construction_complete', 'rows': len(rest), 'cap_faces': len(refined_caps),
                      'report': desc(args.out / 'construction-report.json')}), flush=True)


if __name__ == '__main__':
    main()
