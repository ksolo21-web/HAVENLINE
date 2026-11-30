#!/usr/bin/env python3
"""Append an offline-authored skin and clips to an unchanged unrigged GLB.

The input's binary chunk, geometry accessors, image bytes and material objects
are retained. Joint rest matrices are WORLD matrices in source coordinates.
Animation arrays are LOCAL TRS in joint order. This is not Meshy auto-rigging.
"""
from __future__ import annotations

import argparse
import copy
import hashlib
import json
from pathlib import Path
import struct

import numpy as np
from scipy.spatial.transform import Rotation

from inspect_glb_source import SourceGLB


def sha(data):
    return hashlib.sha256(data).hexdigest()


def matrix_to_trs(matrix):
    matrix = np.asarray(matrix, dtype=float)
    if matrix.shape != (4, 4) or not np.isfinite(matrix).all():
        raise ValueError('Every rest matrix must be finite 4x4')
    if not np.allclose(matrix[3], [0, 0, 0, 1], atol=1e-10, rtol=0):
        raise ValueError('Non-affine rest matrix')
    scale = np.linalg.norm(matrix[:3, :3], axis=0)
    if (scale <= 0).any():
        raise ValueError('Singular rest scale')
    rot = matrix[:3, :3] / scale
    if np.linalg.det(rot) < 0 or not np.allclose(rot.T @ rot, np.eye(3), atol=1e-7, rtol=0):
        raise ValueError('Reflected/sheared rest matrix requires an explicit supported representation')
    return matrix[:3, 3], Rotation.from_matrix(rot).as_quat(), scale


def export_rig(source, destination, *, joint_names, parents,
               joint_world_matrices, joint_indices, weights, clips=(),
               expected_source_sha256=None, overwrite=False, provenance=None):
    source, destination = Path(source).resolve(), Path(destination).resolve()
    if source == destination:
        raise ValueError('The original source must never be overwritten')
    if destination.exists() and not overwrite:
        raise FileExistsError(destination)
    original = SourceGLB(source)
    before = sha(original.bytes)
    if expected_source_sha256 and before != expected_source_sha256:
        raise ValueError('Source SHA256 mismatch')
    doc = copy.deepcopy(original.j)
    instances = [(i, n) for i, n in enumerate(doc['nodes']) if 'mesh' in n]
    if len(instances) != 1 or doc.get('skins') or doc.get('animations'):
        raise ValueError('This exporter requires exactly one unrigged, unanimated mesh instance')
    mesh_node, node = instances[0]
    primitives = doc['meshes'][node['mesh']]['primitives']
    if len(primitives) != 1:
        raise ValueError('This exporter requires one indexed triangle primitive')
    primitive = primitives[0]
    if primitive.get('mode', 4) != 4 or 'indices' not in primitive or primitive.get('targets') or primitive.get('extensions'):
        raise ValueError('Unsupported primitive; do not silently repack it')
    attrs = primitive['attributes']
    if any(k.startswith(('JOINTS_', 'WEIGHTS_')) for k in attrs):
        raise ValueError('Unexpected prior skin attributes')
    vertex_count = original.acc(attrs['POSITION']).shape[0]
    names = list(joint_names)
    count = len(names)
    parent = np.asarray(parents, dtype=np.int64)
    world = np.asarray(joint_world_matrices, dtype=float)
    ji, wt = np.asarray(joint_indices), np.asarray(weights, dtype=float)
    if not 0 < count < 65536 or len(set(names)) != count or not all(isinstance(n, str) and n for n in names):
        raise ValueError('Joint names must be unique non-empty strings')
    if parent.shape != (count,) or world.shape != (count, 4, 4):
        raise ValueError('Joint matrix/hierarchy shape mismatch')
    if np.any(parent < -1) or np.any(parent >= count):
        raise ValueError('Parent index outside hierarchy')
    for i in range(count):
        seen, at = set(), i
        while at != -1:
            if at in seen:
                raise ValueError('Cyclic joint hierarchy')
            seen.add(at)
            at = int(parent[at])
    if ji.shape != (vertex_count, 4) or wt.shape != (vertex_count, 4):
        raise ValueError('Weights must use original vertex order with four influences per vertex')
    if not np.issubdtype(ji.dtype, np.integer) or ji.min() < 0 or ji.max() >= count:
        raise ValueError('Invalid joint indices')
    if not np.isfinite(wt).all() or (wt < 0).any() or np.max(np.abs(wt.sum(1) - 1)) > 2e-6:
        raise ValueError('Weights must already be finite, nonnegative and normalized')
    root_index = len(doc['nodes'])
    joint_nodes = [root_index + 1 + i for i in range(count)]
    doc['nodes'].append({'name': 'OfflineRigRoot', 'children': [joint_nodes[i] for i in range(count) if parent[i] == -1]})
    local_rest = []
    for i in range(count):
        local = world[i] if parent[i] == -1 else np.linalg.solve(world[parent[i]], world[i])
        t, q, s = matrix_to_trs(local)
        local_rest.append((t, q, s))
        n = {'name': names[i], 'translation': t.tolist(), 'rotation': q.tolist(), 'scale': s.tolist()}
        children = [joint_nodes[c] for c in range(count) if parent[c] == i]
        if children:
            n['children'] = children
        doc['nodes'].append(n)
    doc['scenes'][doc.get('scene', 0)]['nodes'].append(root_index)
    mesh_world = original.globals()[mesh_node]
    inverse_bind = np.linalg.inv(world) @ mesh_world
    binary = bytearray(original.binary)

    def append(values, kind, dtype, target=None, minmax=False):
        values = np.ascontiguousarray(values, dtype=dtype)
        if not np.isfinite(values).all():
            raise ValueError('Non-finite appended accessor')
        binary.extend(b'\0' * (-len(binary) % 4))
        offset = len(binary)
        data = values.tobytes()
        binary.extend(data)
        view = {'buffer': 0, 'byteOffset': offset, 'byteLength': len(data)}
        if target is not None:
            view['target'] = target
        doc.setdefault('bufferViews', []).append(view)
        accessor = {'bufferView': len(doc['bufferViews']) - 1,
                    'componentType': 5123 if dtype == '<u2' else 5126,
                    'count': len(values), 'type': kind}
        if minmax:
            accessor['min'] = values.reshape(len(values), -1).min(0).tolist()
            accessor['max'] = values.reshape(len(values), -1).max(0).tolist()
        doc.setdefault('accessors', []).append(accessor)
        return len(doc['accessors']) - 1

    attrs['JOINTS_0'] = append(ji, 'VEC4', '<u2', 34962)
    attrs['WEIGHTS_0'] = append(wt, 'VEC4', '<f4', 34962)
    ibm_index = append(inverse_bind.transpose(0, 2, 1).reshape(count, 16), 'MAT4', '<f4')
    doc['skins'] = [{'name': 'OfflineAuthoredSkin', 'skeleton': root_index,
                     'joints': joint_nodes, 'inverseBindMatrices': ibm_index}]
    doc['nodes'][mesh_node]['skin'] = 0
    if clips:
        doc['animations'] = []
    for clip in clips:
        times = np.asarray(clip['times'], dtype='<f4').reshape(-1, 1)
        if len(times) < 2 or times[0, 0] != 0 or not np.all(np.diff(times[:, 0]) > 0):
            raise ValueError('Clip times must start at zero and increase after float32 conversion')
        time_accessor = append(times, 'SCALAR', '<f4', minmax=True)
        animation = {'name': clip['name'], 'samplers': [], 'channels': []}
        interpolation = clip.get('interpolation', 'LINEAR')
        if interpolation not in ('LINEAR', 'STEP'):
            raise ValueError('Unsupported interpolation')
        channels = list(clip.get('channels', []))
        for key in ('translations', 'rotations', 'scales'):
            if key in clip:
                values = np.asarray(clip[key], dtype=float)
                width = 4 if key == 'rotations' else 3
                if values.shape != (len(times), count, width):
                    raise ValueError(f'{clip["name"]}: {key} shape mismatch')
                channels.extend({'joint': i, 'path': key[:-1], 'values': values[:, i]} for i in range(count))
        targets = set()
        for channel in channels:
            i, path = int(channel['joint']), channel['path']
            if i not in range(count) or path not in ('rotation', 'translation', 'scale') or (i, path) in targets:
                raise ValueError('Invalid or duplicated clip target')
            targets.add((i, path))
            width = 4 if path == 'rotation' else 3
            values = np.asarray(channel['values'], dtype=float)
            if values.shape != (len(times), width):
                raise ValueError(f'{clip["name"]}: {path} channel shape mismatch')
            if path == 'rotation' and np.max(np.abs(np.linalg.norm(values, axis=1) - 1)) > 1e-5:
                raise ValueError('Animation quaternion is not normalized')
            if path == 'scale' and (values <= 0).any():
                raise ValueError('Nonpositive animated scale')
            output = append(values, 'VEC4' if width == 4 else 'VEC3', '<f4')
            animation['samplers'].append({'input': time_accessor, 'output': output, 'interpolation': interpolation})
            animation['channels'].append({'sampler': len(animation['samplers']) - 1,
                                         'target': {'node': joint_nodes[i], 'path': path}})
        if not animation['channels']:
            raise ValueError('Clip contains no TRS channels')
        doc['animations'].append(animation)
    doc['buffers'][0]['byteLength'] = len(binary)
    doc.setdefault('extras', {})['offlineRigProvenance'] = {
        'method': 'offline-authored custom humanoid skin and animation; no Meshy rig service job',
        'retargetCompatibility': 'not validated against Mixamo bind axes',
        'sourceSha256': before, 'originalBinaryPrefixSha256': sha(original.binary),
        'originalBinaryPrefixLength': len(original.binary), **(provenance or {})}
    json_bytes = json.dumps(doc, separators=(',', ':'), allow_nan=False).encode()
    json_bytes += b' ' * (-len(json_bytes) % 4)
    binary.extend(b'\0' * (-len(binary) % 4))
    body = struct.pack('<II', len(json_bytes), 0x4e4f534a) + json_bytes
    body += struct.pack('<II', len(binary), 0x004e4942) + binary
    data = struct.pack('<4sII', b'glTF', 2, len(body) + 12) + body
    destination.parent.mkdir(parents=True, exist_ok=True)
    destination.write_bytes(data)
    if sha(source.read_bytes()) != before:
        raise RuntimeError('Source changed during export')
    if bytes(binary[:len(original.binary)]) != original.binary:
        raise RuntimeError('Original binary prefix was altered')
    report = {'sourceSha256': before, 'candidateSha256': sha(data),
              'sourceBytesUnchanged': True, 'originalBinaryPrefixUnchanged': True,
              'vertexCount': vertex_count, 'jointCount': count,
              'jointNodeMap': dict(zip(names, joint_nodes)),
              'clips': [c['name'] for c in clips], 'qualityApproval': 'NOT_REVIEWED',
              'method': 'OFFLINE_AUTHORED_NOT_MESHY_AUTORIG'}
    destination.with_suffix('.export.json').write_text(json.dumps(report, indent=2) + '\n')
    return report


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('source', type=Path)
    p.add_argument('payload', type=Path, help='rig.json: global rest joint pivots, parents, and NPZ clip channel references')
    p.add_argument('output', type=Path)
    p.add_argument('--overwrite', action='store_true')
    a = p.parse_args()
    payload = json.loads(a.payload.read_text())
    arrays = np.load(a.payload.parent / payload.get('weights_npz', 'weights.npz'), allow_pickle=False)
    archive = np.load(a.payload.parent / payload.get('animations_npz', 'animations.npz'), allow_pickle=False) if payload.get('clips') else None
    names, parents, world = [], [], []
    for j in payload['joints']:
        names.append(j['name'])
        parents.append(-1 if j.get('parent') is None else int(j['parent']))
        matrix = np.eye(4)
        matrix[:3, :3] = Rotation.from_quat(j.get('rest_rotation', [0, 0, 0, 1])).as_matrix() @ np.diag(j.get('rest_scale', [1, 1, 1]))
        matrix[:3, 3] = j['rest_translation']
        world.append(matrix)
    clips = [{'name': c['name'], 'times': archive[c['times_file']], 'interpolation': c.get('interpolation', 'LINEAR'),
              'channels': [{'joint': ch['joint'], 'path': ch['path'], 'values': archive[ch['values_file']]}
                           for ch in c['channels']]} for c in payload.get('clips', [])]
    report = export_rig(a.source, a.output, joint_names=names, parents=parents,
                        joint_world_matrices=world, joint_indices=arrays['joints'],
                        weights=arrays['weights'], clips=clips, expected_source_sha256=payload.get('source_sha256'),
                        overwrite=a.overwrite, provenance=payload.get('provenance'))
    print(json.dumps(report, indent=2))


if __name__ == '__main__':
    main()
