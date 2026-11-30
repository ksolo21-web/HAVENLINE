#!/usr/bin/env python3
"""Bounded, attributes-only UV chart trial for the six added finger sidewalls.

Positions, normals, topology, original UV rows, textures, materials, skin and
animation are retained. Each slot wall is unrolled by its polygon perimeter
and source height into a selected original glove-leather atlas rectangle.
The chart seam is at the slot's distal cutting boundary beyond the mesh.
This produces a trial, not a quality approval.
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


def write_json(path, value):
    path.write_text(json.dumps(value, indent=2, allow_nan=False) + '\n')


def append_uv(model, target, uv, provenance):
    if target.exists():
        raise FileExistsError(target)
    doc = copy.deepcopy(model.j)
    binary = bytearray(model.bin)
    binary.extend(b'\0' * (-len(binary) % 4))
    offset = len(binary)
    data = np.ascontiguousarray(uv, dtype='<f4').tobytes()
    binary.extend(data)
    doc['bufferViews'].append({'buffer': 0, 'byteOffset': offset, 'byteLength': len(data), 'target': 34962})
    doc['accessors'].append({'bufferView': len(doc['bufferViews']) - 1, 'componentType': 5126, 'count': len(uv), 'type': 'VEC2'})
    node = doc['nodes'][model.meshnode]
    doc['meshes'][node['mesh']]['primitives'][0]['attributes']['TEXCOORD_0'] = len(doc['accessors']) - 1
    doc['buffers'][0]['byteLength'] = len(binary)
    doc.setdefault('extras', {})['boundedCapUvTrial'] = provenance
    js = json.dumps(doc, separators=(',', ':'), allow_nan=False).encode()
    js += b' ' * (-len(js) % 4)
    binary.extend(b'\0' * (-len(binary) % 4))
    body = struct.pack('<II', len(js), 0x4e4f534a) + js + struct.pack('<II', len(binary), 0x004e4942) + binary
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_bytes(struct.pack('<4sII', b'glTF', 2, len(body) + 12) + body)
    if bytes(binary[:len(model.bin)]) != model.bin:
        raise AssertionError('Original binary prefix changed')


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('input', type=Path)
    p.add_argument('--expected-sha256', required=True)
    p.add_argument('--patches', required=True, type=Path)
    p.add_argument('--output', required=True, type=Path)
    p.add_argument('--report', required=True, type=Path)
    args = p.parse_args()
    if sha(args.input) != args.expected_sha256:
        raise ValueError('Input GLB differs from frozen selection')
    if args.report.exists():
        raise FileExistsError(args.report)
    source = GLB(args.input)
    arrays_path = ROOT / 'local_rig/hand_repair_append_arrays_v02.npz'
    scope_path = ROOT / 'local_rig/hand_repair_scope_v02.json'
    original_path = ROOT / 'source/01a011c7-d13a-74a3-aff4-45e8890012d9.glb'
    original = GLB(original_path)
    with np.load(arrays_path, allow_pickle=False) as z:
        new_faces = z['new_faces']; wall = z['new_face_is_inner_wall']
    cap_faces = new_faces[wall]
    cap_rows = np.unique(cap_faces)
    if len(cap_faces) != 1271 or len(cap_rows) != 1390 or np.any(cap_rows < len(original.pos)):
        raise ValueError('Unexpected bounded cap inventory')
    if not np.array_equal(source.pos[:len(original.pos)], original.pos):
        raise ValueError('Input does not preserve original source row positions')
    face_is_cap = np.isin(np.arange(len(source.faces)), len(source.faces) - len(new_faces) + np.flatnonzero(wall))
    if np.any(np.any(np.isin(source.faces[~face_is_cap], cap_rows), axis=1)):
        raise ValueError('A proposed UV edit row is shared by a non-cap triangle')
    slots = json.loads(scope_path.read_text())['slots']
    patches = {x['side']: x for x in json.loads(args.patches.read_text())}
    uv = source.uv.copy(); rows = []; assigned = np.zeros(len(source.pos), bool)
    for slot in slots:
        old_uv = np.asarray(slot['authored_cap_uv'], np.float32)
        ids = cap_rows[np.all(source.uv[cap_rows] == old_uv, axis=1)]
        if not len(ids) or np.any(assigned[ids]):
            raise ValueError('Missing or ambiguous source slot UV group')
        assigned[ids] = True
        poly = np.asarray(slot['polygon_xz'], float)
        edges = np.roll(poly, -1, axis=0) - poly
        lengths = np.linalg.norm(edges, axis=1)
        starts = np.r_[0., np.cumsum(lengths[:-1])]
        points = source.pos[ids][:, [0, 2]].astype(float)
        fraction = np.clip(np.einsum('nki,ki->nk', points[:, None] - poly, edges) / lengths[None] ** 2, 0, 1)
        projections = poly + fraction[:, :, None] * edges
        distances = np.linalg.norm(points[:, None] - projections, axis=2)
        segment = distances.argmin(1)
        residual = distances[np.arange(len(ids)), segment]
        if residual.max() > 2e-7:
            raise ValueError('A cap row is not on its declared slot perimeter')
        perimeter = starts[segment] + fraction[np.arange(len(ids)), segment] * lengths[segment]
        height = source.pos[ids, 1].astype(float)
        coordinates = np.column_stack((perimeter, height))
        low, high = coordinates.min(0), coordinates.max(0)
        normalized = (coordinates - low) / (high - low)
        patch = patches[slot['name'][0]]
        x0, y0, x1, y1 = patch['source_pixel_rect_xyxy']
        width, image_height = patch['source_texture_size']
        # Keep all triangle samples inside the selected rectangle by a two-pixel
        # margin. An affine per-slot map is continuous over every shared cap row.
        lower = np.array([(x0 + 2) / width, (y0 + 2) / image_height])
        upper = np.array([(x1 - 2) / width, (y1 - 2) / image_height])
        uv[ids] = (lower + normalized * (upper - lower)).astype(np.float32)
        rows.append({'slot': slot['name'], 'rows': ids.tolist(), 'source_constant_uv': old_uv.tolist(), 'new_unique_uv_count': len(np.unique(uv[ids], axis=0)), 'perimeter_coordinate_range_m': [float(low[0]), float(high[0])], 'source_y_range_m': [float(low[1]), float(high[1])], 'maximum_perimeter_projection_residual_m': float(residual.max()), 'selected_source_pixel_rect_xyxy': patch['source_pixel_rect_xyxy'], 'uv_bounds': [lower.tolist(), upper.tolist()], 'uv_patch_source': 'Original embedded glove texture; image bytes unchanged.'})
    if not np.array_equal(np.flatnonzero(assigned), cap_rows):
        raise ValueError('The six charts do not cover precisely the declared cap rows')
    changed = np.any(uv != source.uv, axis=1)
    if not np.array_equal(changed, assigned) or not np.array_equal(uv[~assigned], source.uv[~assigned]):
        raise AssertionError('UV edit escaped the declared added cap rows')
    tri = uv[cap_faces].astype(float)
    du, dv = tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]
    uv_area = np.abs(du[:, 0] * dv[:, 1] - du[:, 1] * dv[:, 0]) / 2
    provenance = {'status': 'ATTRIBUTE_TRIAL_REQUIRES_TEXTURED_AND_NATIVE_REVIEW', 'input_sha256': args.expected_sha256, 'patch_selection_sha256': sha(args.patches), 'cap_rows_changed': len(cap_rows), 'cap_triangles': len(cap_faces), 'geometry_skin_animation_changed': False, 'texture_images_changed': False, 'method': 'Continuous slot perimeter/source-height charts into original glove-leather atlas rectangles.'}
    append_uv(source, args.output, uv, provenance)
    result = GLB(args.output)
    for key in ['pos', 'norm', 'faces']:
        if not np.array_equal(getattr(result, key), getattr(source, key)):
            raise AssertionError('Numeric geometry changed: ' + key)
    for key in ['skins', 'animations', 'nodes', 'materials', 'images', 'textures', 'samplers']:
        if result.j.get(key) != source.j.get(key):
            raise AssertionError('Non-UV document semantics changed: ' + key)
    if not np.array_equal(result.uv, uv) or not np.array_equal(result.tex, source.tex):
        raise AssertionError('UV/image serialization mismatch')
    if source.skin is not None:
        assert np.array_equal(result.joints, source.joints) and np.array_equal(result.weights, source.weights) and np.array_equal(result.ibm, source.ibm)
    if sha(args.input) != args.expected_sha256:
        raise AssertionError('Input changed')
    report = {'status': 'ATTRIBUTES_ONLY_TRIAL_EXPORTED_NOT_QUALITY_APPROVED', 'input': {'path': str(args.input), 'sha256': args.expected_sha256}, 'output': {'path': str(args.output), 'sha256': sha(args.output)}, 'code_sha256': sha(__file__), 'original_source_sha256': sha(original_path), 'repair_arrays_sha256': sha(arrays_path), 'repair_scope_sha256': sha(scope_path), 'patch_selection_sha256': sha(args.patches), 'changed_uv_rows': cap_rows.tolist(), 'changed_uv_row_count': len(cap_rows), 'cap_triangle_count': len(cap_faces), 'original_uv_rows_exact': bool(np.array_equal(result.uv[:len(original.pos)], original.uv)), 'all_noncap_uv_rows_exact': True, 'all_positions_normals_faces_exact': True, 'all_skin_and_motion_exact': True, 'all_texture_image_bytes_and_material_semantics_exact': True, 'original_binary_prefix_exact': result.bin[:len(source.bin)] == source.bin, 'source_file_unchanged': True, 'new_cap_unique_uvs': int(len(np.unique(uv[cap_rows], axis=0))), 'minimum_cap_uv_triangle_area': float(uv_area.min()), 'zero_area_uv_triangles': np.flatnonzero(uv_area == 0).tolist(), 'slots': rows, 'quality_approval': 'NOT_PROVIDED'}
    args.report.parent.mkdir(parents=True, exist_ok=True)
    write_json(args.report, report)
    print(json.dumps({k: v for k, v in report.items() if k not in ('changed_uv_rows', 'slots')}, indent=2))


if __name__ == '__main__':
    main()
