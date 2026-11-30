#!/usr/bin/env python3
"""Compare an actual exported GLB with its frozen assembled payload, read-only."""
import argparse
import hashlib
import json
from pathlib import Path
import sys

import numpy as np
from scipy.spatial.transform import Rotation

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE / 'deps'))
from render_glb import GLB


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def verify(source, candidate, payload, output):
    source, candidate, payload = Path(source), Path(candidate), Path(payload)
    before = {str(p.resolve()): sha(p) for p in [source, candidate, payload / 'rig.json',
                                                payload / 'weights.npz', payload / 'animations.npz']}
    src, model = GLB(source), GLB(candidate)
    definition = json.loads((payload / 'rig.json').read_text())
    names = [j['name'] for j in definition['joints']]
    nodes = model.skin['joints']
    assert [model.j['nodes'][n]['name'] for n in nodes] == names
    for attribute in ('pos', 'norm', 'uv', 'faces'):
        assert np.array_equal(getattr(src, attribute), getattr(model, attribute)), attribute
    assert model.bin[:len(src.bin)] == src.bin
    weights = np.load(payload / 'weights.npz', allow_pickle=False)
    assert np.array_equal(model.joints, weights['joints'])
    assert np.array_equal(model.weights, weights['weights'])
    arrays = np.load(payload / 'animations.npz', allow_pickle=False)
    animations = model.j.get('animations', [])
    assert [a['name'] for a in animations] == [a['name'] for a in definition['clips']]
    records = []
    for animation, clip in zip(animations, definition['clips']):
        expected = {(int(c['joint']), c['path']): c for c in clip['channels']}
        found = {}
        for channel in animation['channels']:
            target = channel['target']
            key = (nodes.index(target['node']), target['path'])
            assert key not in found
            sampler = animation['samplers'][channel['sampler']]
            assert sampler.get('interpolation', 'LINEAR') == clip['interpolation'] == 'LINEAR'
            assert np.array_equal(model.acc(sampler['input'])[:, 0], arrays[clip['times_file']])
            assert np.array_equal(model.acc(sampler['output']), arrays[expected[key]['values_file']])
            found[key] = channel
        assert set(found) == set(expected)
        records.append({'name': clip['name'], 'channel_count': len(found),
                        'all_stored_times_and_channel_values_exact': True,
                        'samples': len(arrays[clip['times_file']])})
    authored = np.tile(np.eye(4), (len(names), 1, 1))
    for i, joint in enumerate(definition['joints']):
        authored[i, :3, 3] = joint['rest_translation']
        authored[i, :3, :3] = Rotation.from_quat(joint['rest_rotation']).as_matrix() @ np.diag(joint['rest_scale'])
    world = model.globals()[nodes]
    actual_ibm = model.ibm.astype(np.float64)
    actual_local_parent = {c: i for i, n in enumerate(model.j['nodes']) for c in n.get('children', [])}
    for i, joint in enumerate(definition['joints']):
        parent = joint['parent']
        if parent is not None:
            assert actual_local_parent[nodes[i]] == nodes[parent]
    assert np.max(np.abs(world - authored)) <= 1e-12
    expected_ibm = np.linalg.inv(authored).astype(np.float32).astype(np.float64)
    assert np.array_equal(expected_ibm, actual_ibm)
    assert all(sha(p) == h for p, h in before.items())
    report = {'scope': 'Serialized GLB/source/payload mechanics only; no deformation, motion or visual approval',
              'status': 'EXPORTED_PAYLOAD_MECHANICS_MATCH', 'candidate_sha256': sha(candidate),
              'source_sha256': sha(source), 'script_sha256': sha(__file__),
              'joint_count': len(names), 'source_position_normal_uv_face_arrays_exact': True,
              'original_repaired_source_binary_prefix_exact': True,
              'all_packed_joint_and_weight_entries_exact': True,
              'all_authored_rest_global_matrices_match_max_error': float(np.max(np.abs(world - authored))),
              'inverse_binds_exact_float32_encoding_of_authored_world_inverse': True,
              'all_nonroot_parent_links_match': True,
              'clips': records, 'inputs_unchanged': True, 'input_sha256': before,
              'quality_approval': 'NOT_PROVIDED'}
    output = Path(output)
    output.parent.mkdir(parents=True, exist_ok=True)
    if output.exists():
        raise FileExistsError(output)
    output.write_text(json.dumps(report, indent=2, allow_nan=False) + '\n')
    print(json.dumps({k: v for k, v in report.items() if k not in ['clips', 'input_sha256']}))


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('source', type=Path)
    p.add_argument('candidate', type=Path)
    p.add_argument('payload', type=Path)
    p.add_argument('--out', type=Path, required=True)
    args = p.parse_args()
    verify(args.source, args.candidate, args.payload, args.out)
