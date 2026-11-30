#!/usr/bin/env python3
"""Closest outward boundary-normal trial; geometry and motion remain exact.

Match the unchanged outer normal where possible. Otherwise follow the shortest
angular path toward it only as far as every incident cap face's positive
outward margin permits. This removes the remaining arbitrary half-blend seam
without introducing inward normals. The original outer rows stay untouched.
This is a local shading trial, not a geometry repair or quality approval.
"""
from pathlib import Path
import argparse
import copy
import hashlib
import json
import struct
import sys
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'pipeline_tools/deps'))
from render_glb import GLB


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def unit(values):
    length = np.linalg.norm(values, axis=-1, keepdims=True)
    if np.any(length < 1e-12):
        raise ValueError('Undefined or cancelling normal direction')
    return values / length


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('input', type=Path)
    parser.add_argument('--expected-sha256', required=True)
    parser.add_argument('--minimum-outward-dot', type=float, default=.1)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--report', type=Path, required=True)
    args = parser.parse_args()
    if args.output.exists() or args.report.exists():
        raise FileExistsError('Never overwrite a frozen normal trial')
    if not 0 < args.minimum_outward_dot < .5:
        raise ValueError('Require an explicit positive outward hemisphere margin')
    if sha(args.input) != args.expected_sha256:
        raise ValueError('Input differs from the frozen UV trial')
    model = GLB(args.input)
    arrays_path = ROOT / 'local_rig/hand_repair_append_arrays_v02.npz'
    with np.load(arrays_path, allow_pickle=False) as z:
        cap_face_ids = len(model.faces) - len(z['new_faces']) + np.flatnonzero(z['new_face_is_inner_wall'])
    caps = model.faces[cap_face_ids]
    cap_rows = np.unique(caps)
    if len(caps) != 1271 or len(cap_rows) != 1390 or np.min(cap_rows) < 100351:
        raise ValueError('Unexpected added-cap region')
    all_cap_mask = np.zeros(len(model.faces), bool); all_cap_mask[cap_face_ids] = True
    outer_rows = np.unique(model.faces[~all_cap_mask])
    if np.intersect1d(outer_rows, cap_rows).size:
        raise ValueError('A cap accessor row is used by an outer face')
    points, weld = np.unique(model.pos, axis=0, return_inverse=True)
    outer_sum = np.zeros((len(points), 3)); outer_count = np.zeros(len(points), int)
    np.add.at(outer_sum, weld[outer_rows], model.norm[outer_rows].astype(float))
    np.add.at(outer_count, weld[outer_rows], 1)
    cap_sum = np.zeros((len(points), 3)); cap_count = np.zeros(len(points), int)
    np.add.at(cap_sum, weld[cap_rows], model.norm[cap_rows].astype(float))
    np.add.at(cap_count, weld[cap_rows], 1)
    cap_nodes = np.unique(weld[cap_rows])
    base = unit(cap_sum[cap_nodes])
    boundary = outer_count[cap_nodes] > 0
    outer = np.zeros_like(base); outer[boundary] = unit(outer_sum[cap_nodes[boundary]])
    tri = model.pos[caps].astype(float)
    face_normal = unit(np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]))
    incident = {int(node): [] for node in cap_nodes}
    for fi, face in enumerate(caps):
        for node in np.unique(weld[face]):
            incident[int(node)].append(fi)
    proposal = base.copy()
    angular_fractions = np.zeros(len(cap_nodes))
    for k in np.flatnonzero(boundary):
        normals_here = face_normal[incident[int(cap_nodes[k])]]
        if np.min(normals_here @ base[k]) < args.minimum_outward_dot:
            raise ValueError('The starting cap-side normal violates the outward margin')
        dot = float(np.clip(base[k] @ outer[k], -1, 1))
        angle = float(np.arccos(dot))
        if angle < 1e-10 or np.min(normals_here @ outer[k]) >= args.minimum_outward_dot:
            proposal[k] = outer[k]; angular_fractions[k] = 1.
            continue
        tangent = unit((outer[k] - dot * base[k])[None])[0]
        lo, hi = 0., 1.
        for _ in range(48):
            fraction = (lo + hi) / 2
            trial = np.cos(fraction * angle) * base[k] + np.sin(fraction * angle) * tangent
            if np.min(normals_here @ trial) >= args.minimum_outward_dot + 1e-7:
                lo = fraction
            else:
                hi = fraction
        proposal[k] = np.cos(lo * angle) * base[k] + np.sin(lo * angle) * tangent
        angular_fractions[k] = lo
    normals = model.norm.copy()
    index = np.searchsorted(cap_nodes, weld[cap_rows])
    normals[cap_rows] = proposal[index].astype(np.float32)
    changed = np.any(normals != model.norm, axis=1)
    if np.any(changed[outer_rows]) or np.any(changed[:100351]):
        raise AssertionError('Normal change escaped the added cap rows')
    corner_dot = np.einsum('fki,fi->fk', normals[caps].astype(float), face_normal)
    if np.min(corner_dot) < args.minimum_outward_dot:
        raise ValueError('Serialized cap normal violates the outward face margin')
    old_angle = np.degrees(np.arccos(np.clip(np.sum(base[boundary] * outer[boundary], axis=1), -1, 1)))
    new_angle = np.degrees(np.arccos(np.clip(np.sum(proposal[boundary] * outer[boundary], axis=1), -1, 1)))
    doc = copy.deepcopy(model.j); binary = bytearray(model.bin)
    binary.extend(b'\0' * (-len(binary) % 4)); offset = len(binary)
    payload = np.ascontiguousarray(normals, dtype='<f4').tobytes(); binary.extend(payload)
    doc['bufferViews'].append({'buffer': 0, 'byteOffset': offset, 'byteLength': len(payload), 'target': 34962})
    doc['accessors'].append({'bufferView': len(doc['bufferViews']) - 1, 'componentType': 5126, 'count': len(normals), 'type': 'VEC3'})
    node = doc['nodes'][model.meshnode]
    doc['meshes'][node['mesh']]['primitives'][0]['attributes']['NORMAL'] = len(doc['accessors']) - 1
    doc['buffers'][0]['byteLength'] = len(binary)
    doc.setdefault('extras', {})['boundedCapNormalTrial'] = {'input_sha256': args.expected_sha256, 'minimum_outward_dot': args.minimum_outward_dot, 'method': 'Follow shortest angular path to unchanged outer-boundary normal, stopping at the first incident-face outward margin.', 'quality_approval': 'NOT_PROVIDED'}
    js = json.dumps(doc, separators=(',', ':'), allow_nan=False).encode(); js += b' ' * (-len(js) % 4)
    binary.extend(b'\0' * (-len(binary) % 4))
    body = struct.pack('<II', len(js), 0x4e4f534a) + js + struct.pack('<II', len(binary), 0x004e4942) + binary
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_bytes(struct.pack('<4sII', b'glTF', 2, len(body) + 12) + body)
    result = GLB(args.output)
    for key in ['pos', 'uv', 'faces', 'joints', 'weights', 'ibm']:
        if hasattr(model, key) and not np.array_equal(getattr(result, key), getattr(model, key)):
            raise AssertionError('Non-normal array changed: ' + key)
    for key in ['skins', 'animations', 'nodes', 'materials', 'images', 'textures', 'samplers']:
        if result.j.get(key) != model.j.get(key):
            raise AssertionError('Non-normal semantics changed: ' + key)
    if not np.array_equal(result.norm[~changed], model.norm[~changed]) or not np.array_equal(result.norm, normals):
        raise AssertionError('Normal serialization mismatch')
    assert result.bin[:len(model.bin)] == model.bin and sha(args.input) == args.expected_sha256
    report = {'status': 'BOUNDED_NORMAL_DIAGNOSTIC_NOT_QUALITY_APPROVED', 'input': {'path': str(args.input), 'sha256': args.expected_sha256}, 'output': {'path': str(args.output), 'sha256': sha(args.output)}, 'code_sha256': sha(__file__), 'repair_arrays_sha256': sha(arrays_path), 'minimum_outward_dot_required': args.minimum_outward_dot, 'boundary_nodes_matching_outer_normal': int(np.sum(angular_fractions[boundary] == 1)), 'boundary_nodes_clamped_by_outward_margin': int(np.sum(angular_fractions[boundary] < 1)), 'changed_normal_row_count': int(changed.sum()), 'changed_normal_rows': np.flatnonzero(changed).tolist(), 'cap_row_count': len(cap_rows), 'cap_welded_points': len(cap_nodes), 'cap_boundary_welded_points': int(boundary.sum()), 'original_and_noncap_normals_exact': True, 'positions_uv_faces_skin_motion_images_materials_exact': True, 'input_binary_prefix_exact': True, 'unit_normal_error_max': float(np.max(np.abs(np.linalg.norm(normals[cap_rows].astype(float), axis=1) - 1))), 'outward_rest_face_corner_dot_minimum': float(corner_dot.min()), 'old_boundary_angle_degrees_quantiles': np.quantile(old_angle, [0, .1, .5, .9, 1]).tolist(), 'new_boundary_angle_degrees_quantiles': np.quantile(new_angle, [0, .1, .5, .9, 1]).tolist(), 'limits': ['This changes the shading field, not physical wall geometry or contact.', 'Original outer normals remain exact. Full boundary matching is limited by each incident cap face outward margin.', 'Native PBR, moving normals and visual appearance require fresh review.'], 'quality_approval': 'NOT_PROVIDED'}
    args.report.parent.mkdir(parents=True, exist_ok=True)
    args.report.write_text(json.dumps(report, indent=2) + '\n')
    print(json.dumps({k: v for k, v in report.items() if k != 'changed_normal_rows'}, indent=2))


if __name__ == '__main__':
    main()
