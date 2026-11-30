#!/usr/bin/env python3
"""Encode a bounded hand patch without repacking any original binary data.

Input NPZ: removed_face_ids; new_positions, new_normals, new_uvs; new_faces.
New face indices are global: original rows first, appended rows after them.
Optional new_vertex_source_face_ids and new_vertex_barycentric audit cut points.
The output intentionally changes hand geometry, so whole-source parity is false.
"""
from __future__ import annotations

import argparse
import copy
import hashlib
import json
from pathlib import Path
import struct

import numpy as np

from inspect_glb_source import SourceGLB


def sha(data):
    return hashlib.sha256(data).hexdigest()


def packed(doc, binary, index):
    a = doc['accessors'][index]
    if a.get('sparse') or 'bufferView' not in a:
        raise ValueError('Sparse/implicit accessor is outside this patch contract')
    view = doc['bufferViews'][a['bufferView']]
    if view.get('buffer', 0) != 0:
        raise ValueError('External buffer is unsupported')
    width = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a['type']]
    size = {5121: 1, 5123: 2, 5125: 4, 5126: 4}[a['componentType']] * width
    stride = view.get('byteStride', size)
    start = view.get('byteOffset', 0) + a.get('byteOffset', 0)
    return b''.join(binary[start+i*stride:start+i*stride+size] for i in range(a['count']))


def scope_membership(triangle_positions, regions, tolerance):
    answer = np.zeros(len(triangle_positions), dtype=bool)
    for region in regions:
        lo, hi = np.asarray(region['bounds_min'], float), np.asarray(region['bounds_max'], float)
        if lo.shape != (3,) or hi.shape != (3,) or not np.isfinite([lo, hi]).all() or np.any(lo >= hi):
            raise ValueError('Invalid declared region bounds')
        answer |= np.all((triangle_positions >= lo-tolerance) & (triangle_positions <= hi+tolerance), axis=(1, 2))
    return answer


def topology(positions, faces, quantum=None):
    locations = positions if quantum is None else np.rint(positions.astype(float) / quantum).astype(np.int64)
    _, inverse = np.unique(locations, axis=0, return_inverse=True)
    mapped = inverse[faces]
    edges = np.sort(np.concatenate([mapped[:, [0, 1]], mapped[:, [1, 2]], mapped[:, [2, 0]]]), axis=1)
    unique, counts = np.unique(edges, axis=0, return_counts=True)
    nonzero = unique[:, 0] != unique[:, 1]
    duplicates = np.unique(np.sort(mapped, axis=1), axis=0, return_counts=True)[1]
    return {'positionQuantization': quantum, 'referencedGeometricVertices': int(len(np.unique(mapped))),
            'boundaryEdges': int(np.sum((counts == 1) & nonzero)),
            'nonManifoldEdges': int(np.sum((counts > 2) & nonzero)),
            'collapsedTriangleCount': int(np.sum(np.any(np.diff(np.sort(mapped, axis=1), axis=1) == 0, axis=1))),
            'duplicateGeometricTriangleExcess': int(np.sum(duplicates - 1)),
            'caveat': 'Global coincident-position weld statistics; not a self-intersection or visual-quality approval.'}


def encode(source, repair, scope_path, output, overwrite=False):
    source, repair, scope_path, output = [Path(p).resolve() for p in (source, repair, scope_path, output)]
    if source == output or output in (repair, scope_path):
        raise ValueError('An input must never be overwritten')
    if output.exists() and not overwrite:
        raise FileExistsError(output)
    original = SourceGLB(source)
    before = sha(original.bytes)
    scope = json.loads(scope_path.read_text())
    if scope['source_sha256'] != before:
        raise ValueError('Patch scope is bound to a different source hash')
    regions = scope.get('regions', [])
    if not regions:
        raise ValueError('Explicit bounded hand regions are required')
    tolerance = 1e-7
    doc = copy.deepcopy(original.j)
    nodes = [i for i, n in enumerate(doc['nodes']) if 'mesh' in n]
    if len(nodes) != 1 or doc.get('skins') or doc.get('animations'):
        raise ValueError('Expected one unrigged, unanimated source mesh')
    mesh_node = nodes[0]
    if not np.array_equal(original.globals()[mesh_node], np.eye(4)):
        raise ValueError('This patch contract uses an identity source mesh transform')
    primitives = doc['meshes'][doc['nodes'][mesh_node]['mesh']]['primitives']
    if len(primitives) != 1:
        raise ValueError('Expected one source primitive')
    primitive = primitives[0]
    attributes = primitive['attributes']
    if set(attributes) != {'POSITION', 'NORMAL', 'TEXCOORD_0'} or primitive.get('mode', 4) != 4 or primitive.get('targets') or primitive.get('extensions'):
        raise ValueError('Unsupported source attributes/primitive; no implicit loss is permitted')
    if any(doc['accessors'][index]['componentType'] != 5126 for index in attributes.values()):
        raise ValueError('This patch supports float32 source POSITION/NORMAL/UV only')
    positions = original.acc(attributes['POSITION'])
    normals = original.acc(attributes['NORMAL'])
    uvs = original.acc(attributes['TEXCOORD_0'])
    faces = original.acc(primitive['indices']).reshape(-1, 3).astype(np.int64)
    count = len(positions)
    data = np.load(repair, allow_pickle=False)
    removed = np.asarray(data['removed_face_ids'])
    if removed.ndim != 1 or not np.issubdtype(removed.dtype, np.integer) or len(np.unique(removed)) != len(removed):
        raise ValueError('Removed face IDs must be a unique integer vector')
    if len(removed) and (removed.min() < 0 or removed.max() >= len(faces)):
        raise ValueError('Removed face ID outside original triangle list')
    additions = {key: np.asarray(data[value], dtype='<f4') for key, value in
                 [('POSITION', 'new_positions'), ('NORMAL', 'new_normals'), ('TEXCOORD_0', 'new_uvs')]}
    new_count = len(additions['POSITION'])
    for key, width in [('POSITION', 3), ('NORMAL', 3), ('TEXCOORD_0', 2)]:
        if additions[key].shape != (new_count, width) or not np.isfinite(additions[key]).all():
            raise ValueError(f'Invalid patch {key} array')
    if new_count and np.max(np.abs(np.linalg.norm(additions['NORMAL'], axis=1)-1)) > 1e-3:
        raise ValueError('New normals must be explicitly normalized')
    if new_count and not np.all(scope_membership(additions['POSITION'][:, None, :], regions, tolerance)):
        raise ValueError('Appended vertex rows reach outside declared hand regions')
    new_faces = np.asarray(data['new_faces'])
    if new_faces.ndim != 2 or new_faces.shape[1] != 3 or not np.issubdtype(new_faces.dtype, np.integer):
        raise ValueError('new_faces must be an integer [N,3] array using global vertex IDs')
    if len(new_faces) and (new_faces.min() < 0 or new_faces.max() >= count + new_count):
        raise ValueError('New face references an unavailable vertex')
    all_positions = np.concatenate([positions, additions['POSITION']])
    source_in_scope = scope_membership(positions[faces], regions, tolerance)
    if len(removed) and not np.all(source_in_scope[removed]):
        raise ValueError('Removal reaches outside declared hand regions')
    if len(new_faces) and not np.all(scope_membership(all_positions[new_faces], regions, tolerance)):
        raise ValueError('New faces reach outside declared hand regions')
    keep_mask = np.ones(len(faces), dtype=bool)
    keep_mask[removed] = False
    retained_ids = np.flatnonzero(keep_mask)
    final_faces = np.concatenate([faces[keep_mask], new_faces.astype(np.int64)])
    twice_area = np.linalg.norm(np.cross(all_positions[new_faces[:, 1]]-all_positions[new_faces[:, 0]],
                                        all_positions[new_faces[:, 2]]-all_positions[new_faces[:, 0]]), axis=1) if len(new_faces) else np.array([])
    if np.any(twice_area == 0):
        raise ValueError('Patch contains zero-area triangles after float32 encoding')
    barycentric_report = {'status': 'NOT_SUPPLIED'}
    if 'new_vertex_source_face_ids' in data.files or 'new_vertex_barycentric' in data.files:
        donor = np.asarray(data['new_vertex_source_face_ids'], dtype=np.int64)
        bary = np.asarray(data['new_vertex_barycentric'], dtype=float)
        if donor.shape != (new_count,) or bary.shape != (new_count, 3) or not np.isfinite(bary).all():
            raise ValueError('Invalid barycentric provenance arrays')
        if np.any(donor < -1) or np.any(donor >= len(faces)):
            raise ValueError('Barycentric donor face outside original mesh')
        selected = donor >= 0
        if selected.any():
            b = bary[selected]
            if np.max(np.abs(b.sum(1)-1)) > 1e-7 or np.any(b < -1e-7):
                raise ValueError('Invalid surface barycentrics')
            expected_positions = np.einsum('ni,nij->nj', b, positions[faces[donor[selected]]])
            expected_uvs = np.einsum('ni,nij->nj', b, uvs[faces[donor[selected]]])
            pos_error = float(np.max(np.abs(expected_positions-additions['POSITION'][selected])))
            uv_error = float(np.max(np.abs(expected_uvs-additions['TEXCOORD_0'][selected])))
            if pos_error > 2e-6 or uv_error > 2e-6:
                raise ValueError(f'Claimed source-interpolated patch rows disagree: position={pos_error}, UV={uv_error}')
        else:
            pos_error = uv_error = None
        barycentric_report = {'status': 'AUDITED', 'surfaceInterpolatedVertices': int(selected.sum()),
                              'authoredVertices': int((~selected).sum()),
                              'positionMaxAbsResidual': pos_error, 'uvMaxAbsResidual': uv_error,
                              'normals': 'New cap normals are authored, not asserted equal to original outer-surface normals.'}
    binary = bytearray(original.binary)

    def append(raw, accessor_template, entries, target, values=None):
        binary.extend(b'\0' * (-len(binary) % 4))
        start = len(binary)
        binary.extend(raw)
        doc['bufferViews'].append({'buffer': 0, 'byteOffset': start, 'byteLength': len(raw), 'target': target})
        accessor = copy.deepcopy(accessor_template)
        accessor.update(bufferView=len(doc['bufferViews'])-1, byteOffset=0, count=int(entries))
        if values is not None and ('min' in accessor or 'max' in accessor):
            accessor['min'] = np.min(values, axis=0).tolist()
            accessor['max'] = np.max(values, axis=0).tolist()
        doc['accessors'].append(accessor)
        return len(doc['accessors'])-1

    source_accessors = dict(attributes)
    for semantic in ['POSITION', 'NORMAL', 'TEXCOORD_0']:
        old_index = source_accessors[semantic]
        raw = packed(original.j, original.binary, old_index) + additions[semantic].tobytes()
        values = np.concatenate([original.acc(old_index), additions[semantic]])
        attributes[semantic] = append(raw, original.j['accessors'][old_index], count+new_count, 34962, values)
    old_index = original.j['meshes'][original.j['nodes'][mesh_node]['mesh']]['primitives'][0]['indices']
    old_accessor = original.j['accessors'][old_index]
    dtype = {5121: '<u1', 5123: '<u2', 5125: '<u4'}[old_accessor['componentType']]
    if len(final_faces) and final_faces.max() > np.iinfo(np.dtype(dtype)).max:
        raise ValueError('Patch would overflow original index encoding; no silent conversion')
    source_index_bytes = packed(original.j, original.binary, old_index)
    source_index_rows = np.frombuffer(source_index_bytes, dtype=dtype).reshape(-1, 3)
    final_index_bytes = source_index_rows[keep_mask].tobytes() + np.asarray(new_faces, dtype=dtype).tobytes()
    primitive['indices'] = append(final_index_bytes, old_accessor, final_faces.size, 34963,
                                  final_faces.reshape(-1, 1))
    doc['buffers'][0]['byteLength'] = len(binary)
    geometry_changed = bool(len(removed) or new_count or len(new_faces))
    doc.setdefault('extras', {})['boundedHandRepair'] = {
        'originalSourceSha256': before, 'patchSha256': sha(repair.read_bytes()),
        'scopeSha256': sha(scope_path.read_bytes()), 'method': scope.get('method'),
        'geometryIntentionallyChanged': geometry_changed,
        'strictOriginalWholeMeshParityExpected': not geometry_changed,
        'originalAccessorRowsRetainedAsPrefix': True,
        'originalUnreferencedHandRowsRetained': True,
        'materialsAndImagesUnchanged': True, 'qualityApproval': 'NOT_REVIEWED'}
    jb = json.dumps(doc, separators=(',', ':'), allow_nan=False).encode()
    jb += b' ' * (-len(jb) % 4)
    binary.extend(b'\0' * (-len(binary) % 4))
    body = struct.pack('<II', len(jb), 0x4e4f534a) + jb + struct.pack('<II', len(binary), 0x004e4942) + binary
    encoded = struct.pack('<4sII', b'glTF', 2, len(body)+12) + body
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_bytes(encoded)
    observed = SourceGLB(output)
    observed_primitive = observed.j['meshes'][observed.j['nodes'][mesh_node]['mesh']]['primitives'][0]
    row_proof = {name: packed(observed.j, observed.binary, observed_primitive['attributes'][name])[:len(packed(original.j, original.binary, old))] == packed(original.j, original.binary, old)
                 for name, old in source_accessors.items()}
    observed_indices = packed(observed.j, observed.binary, observed_primitive['indices'])
    retained_bytes = source_index_rows[keep_mask].tobytes()
    material_fields = ['materials', 'images', 'textures', 'samplers']
    metadata_equal = all(observed.j.get(key) == original.j.get(key) for key in material_fields)
    used = np.unique(final_faces)
    old_used = used[used < count]
    image_hashes = []
    for image in original.j.get('images', []):
        if 'bufferView' not in image:
            raise ValueError('Expected embedded images')
        view = original.j['bufferViews'][image['bufferView']]
        offset = view.get('byteOffset', 0)
        image_hashes.append(sha(original.binary[offset:offset+view['byteLength']]))
    report = {'sourceSha256': before, 'repairedSha256': sha(encoded),
              'sourceUnchanged': sha(source.read_bytes()) == before,
              'repairInputSha256': sha(repair.read_bytes()), 'scopeSha256': sha(scope_path.read_bytes()),
              'encoderSha256': sha(Path(__file__).read_bytes()),
              'geometryIntentionallyChanged': geometry_changed,
              'strictOriginalWholeMeshParity': not geometry_changed,
              'strictOriginalWholeMeshParityExplanation': 'Hand triangles/accessor counts change intentionally. This is not an exact whole-source geometry pass.',
              'originalBinaryPrefixUnchanged': observed.binary[:len(original.binary)] == original.binary,
              'originalAccessorRowsExact': row_proof,
              'retainedOriginalFaceTripletsAndEncodingExact': observed_indices[:len(retained_bytes)] == retained_bytes,
              'allRemovedFacesInsideDeclaredRegions': bool(np.all(source_in_scope[removed])),
              'allOriginalFacesOutsideDeclaredRegionsRetained': bool(np.all(keep_mask[~source_in_scope])),
              'allAddedFacesInsideDeclaredRegions': bool(np.all(scope_membership(all_positions[new_faces], regions, tolerance))),
              'allAppendedRowsInsideDeclaredRegions': bool(np.all(scope_membership(additions['POSITION'][:, None, :], regions, tolerance))),
              'regionDeclaration': regions, 'regionToleranceSourceUnits': tolerance,
              'regionMeaning': 'Bounding boxes supplied by the hand modeler; actual anatomical scope and appearance still require independent review.',
              'materialImageTextureSamplerMetadataExact': metadata_equal,
              'embeddedImageSha256': image_hashes,
              'originalVertices': count, 'appendedVertices': new_count, 'totalVertices': count+new_count,
              'referencedVertices': len(used), 'originalNowUnreferencedVertices': int(count-len(old_used)),
              'originalFaces': len(faces), 'removedFaces': len(removed), 'retainedFaces': len(retained_ids),
              'addedFaces': len(new_faces), 'finalFaces': len(final_faces),
              'retainedSourceFaceIdsSha256': sha(retained_ids.astype('<i8').tobytes()),
              'removedSourceFaceIdsSha256': sha(np.sort(removed).astype('<i8').tobytes()),
              'surfaceInterpolation': barycentric_report,
              'sourceTopologyExactPositions': topology(positions, faces),
              'repairedTopologyExactPositions': topology(all_positions, final_faces),
              'sourceTopologyAt1eMinus7': topology(positions, faces, 1e-7),
              'repairedTopologyAt1eMinus7': topology(all_positions, final_faces, 1e-7),
              'qualityApproval': 'NOT_APPROVED_BY_EXPORT_OR_INTEGRITY_CHECK'}
    keys = ['sourceUnchanged', 'originalBinaryPrefixUnchanged', 'retainedOriginalFaceTripletsAndEncodingExact',
            'allRemovedFacesInsideDeclaredRegions', 'allOriginalFacesOutsideDeclaredRegionsRetained',
            'allAddedFacesInsideDeclaredRegions', 'allAppendedRowsInsideDeclaredRegions', 'materialImageTextureSamplerMetadataExact']
    report['boundedPreservationIntegrityPass'] = all(report[key] for key in keys) and all(row_proof.values())
    output.with_suffix('.repair-integrity.json').write_text(json.dumps(report, indent=2, allow_nan=False)+'\n')
    np.savez_compressed(output.with_suffix('.repair-face-map.npz'), retained_source_face_ids=retained_ids,
                        removed_source_face_ids=np.sort(removed), referenced_vertices=used)
    if not report['boundedPreservationIntegrityPass']:
        raise RuntimeError('Encoded patch failed bounded preservation verification')
    return report


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('source', type=Path)
    p.add_argument('repair', type=Path)
    p.add_argument('scope', type=Path)
    p.add_argument('output', type=Path)
    p.add_argument('--overwrite', action='store_true')
    a = p.parse_args()
    report = encode(a.source, a.repair, a.scope, a.output, a.overwrite)
    print(json.dumps({key: report[key] for key in ['sourceSha256', 'repairedSha256', 'boundedPreservationIntegrityPass',
                                                 'strictOriginalWholeMeshParity', 'removedFaces', 'addedFaces',
                                                 'appendedVertices', 'originalNowUnreferencedVertices']}, indent=2))


if __name__ == '__main__':
    main()
