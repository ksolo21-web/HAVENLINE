#!/usr/bin/env python3
"""Small synthetic mechanics fixture; never scans or exports the character."""
from pathlib import Path
import argparse
import hashlib
import io
import json
import struct
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import final_candidate_scan as scan


def fixture_glb(path, skinned):
    binary = bytearray()
    views, accessors = [], []
    def view(data):
        while len(binary) % 4:
            binary.append(0)
        index = len(views)
        views.append({'buffer': 0, 'byteOffset': len(binary), 'byteLength': len(data)})
        binary.extend(data)
        return index
    def accessor(array, component, kind):
        a = np.ascontiguousarray(array)
        index = len(accessors)
        accessors.append({'bufferView': view(a.tobytes()), 'componentType': component,
                          'count': len(a), 'type': kind})
        return index
    p = np.array([[0, 0, 0], [1, 0, 0], [0, 1, 0],
                  [.25, .25, 1], [.75, .25, 1], [.25, .75, 1]], dtype='<f4')
    normal = np.tile(np.array([0, 0, 1], dtype='<f4'), (6, 1))
    uv = np.array([[0, 0], [1, 0], [0, 1]] * 2, dtype='<f4')
    attributes = {'POSITION': accessor(p, 5126, 'VEC3'),
                  'NORMAL': accessor(normal, 5126, 'VEC3'),
                  'TEXCOORD_0': accessor(uv, 5126, 'VEC2')}
    indices = accessor(np.arange(6, dtype='<u2'), 5123, 'SCALAR')
    document = {'asset': {'version': '2.0', 'generator': 'two-triangle scan mechanics fixture'},
                'nodes': [{'name': 'FixtureMesh', 'mesh': 0}], 'scenes': [{'nodes': [0]}], 'scene': 0,
                'meshes': [{'primitives': [{'attributes': attributes, 'indices': indices, 'material': 0}]}],
                'materials': [{'pbrMetallicRoughness': {'baseColorTexture': {'index': 0}}}],
                'textures': [{'source': 0}]}
    if skinned:
        joints = np.zeros((6, 4), dtype='<u2')
        joints[3:, 0] = 1
        weights = np.zeros((6, 4), dtype='<f4')
        weights[:, 0] = 1
        attributes.update(JOINTS_0=accessor(joints, 5123, 'VEC4'),
                          WEIGHTS_0=accessor(weights, 5126, 'VEC4'))
        ibm = np.tile(np.eye(4, dtype='<f4').reshape(1, 16), (2, 1))
        document['skins'] = [{'joints': [1, 2], 'skeleton': 1,
                              'inverseBindMatrices': accessor(ibm, 5126, 'MAT4')}]
        document['nodes'][0]['skin'] = 0
        document['nodes'].extend([{'name': 'FixtureRoot', 'children': [2]}, {'name': 'MovingTriangle'}])
        document['scenes'][0]['nodes'].append(1)
        document['animations'] = []
        for name, times, z in [('Crossing', [0, .013, .031], [0, -1, -2]),
                                ('Omitted', [0, .031], [0, 0]),
                                ('Returning', [0, .017, .039], [0, -1, 0])]:
            values = np.zeros((len(times), 3), dtype='<f4')
            values[:, 2] = z
            document['animations'].append({'name': name,
                'samplers': [{'input': accessor(np.asarray(times, dtype='<f4'), 5126, 'SCALAR'),
                              'output': accessor(values, 5126, 'VEC3'), 'interpolation': 'LINEAR'}],
                'channels': [{'sampler': 0, 'target': {'node': 2, 'path': 'translation'}}]})
    image = io.BytesIO()
    Image.new('RGB', (1, 1), (100, 100, 100)).save(image, format='PNG')
    document['images'] = [{'bufferView': view(image.getvalue()), 'mimeType': 'image/png'}]
    while len(binary) % 4:
        binary.append(0)
    document.update(bufferViews=views, accessors=accessors, buffers=[{'byteLength': len(binary)}])
    header = json.dumps(document, separators=(',', ':')).encode()
    header += b' ' * (-len(header) % 4)
    data = struct.pack('<III', 0x46546c67, 2, 12 + 8 + len(header) + 8 + len(binary))
    data += struct.pack('<II', len(header), 0x4e4f534a) + header
    data += struct.pack('<II', len(binary), 0x004e4942) + binary
    path.write_bytes(data)


def main(output):
    output = output.resolve()
    if output.exists():
        raise ValueError('Use a new fixture directory')
    output.mkdir(parents=True)
    source, candidate = output / 'synthetic-source.glb', output / 'synthetic-skin.glb'
    fixture_glb(source, False)
    fixture_glb(candidate, True)
    source_hash, candidate_hash = scan.digest(source), scan.digest(candidate)
    checks = []
    def checked(name, condition):
        assert condition, name
        checks.append({'case': name, 'passed': True})
    core_checks = scan.collision.synthetic_checks()
    checked('verified core directed/coplanar/shared-boundary fixtures', all(c['passed'] for c in core_checks))
    model = scan.GLB(candidate)
    p = model.pose(0, float(np.float32(.013)))[0]
    original, original_stats = scan.collision.scan(p, model.faces, np.ones(len(model.faces), bool))
    batched, batched_stats = scan.whole_surface_scan(p, model.faces, 1)
    checked('pair batching retains actual core events', scan.encoded(list(original.values())) == scan.encoded(list(batched.values())))
    checked('pair batching retains integer core observations', all(batched_stats[k] == v for k, v in original_stats.items() if isinstance(v, int)))
    plan_path = scan.prepare(source, candidate, output / 'run', source_hash, candidate_hash,
                             pair_batch=1, selected_clips=['Crossing', 'Returning'])
    plan = scan.read_json(plan_path)
    checked('noncontiguous clip subset remains explicit', plan['clip_scope'] == 'EXPLICIT_SUBSET' and [c['index'] for c in plan['clips']] == [0, 2] and plan['omitted_clips'][0]['name'] == 'Omitted')
    checked('all stored keys preserved with <=1/120s gaps', all(c['all_stored_key_times_present'] and c['maximum_sample_interval_s'] <= 1 / 120 + 2e-14 for c in plan['clips']))
    first = scan.run(plan_path, workers=2, chunk_size=1, max_new_poses=2)
    checked('bounded execution reports incomplete coverage', first['coverage_status'] == 'INCOMPLETE' and first['completed_poses'] == 2)
    prior = {str(p): (scan.digest(p), p.stat().st_mtime_ns) for p in (output / 'run/poses').rglob('*') if p.is_file()}
    second = scan.run(plan_path, workers=2, chunk_size=2)
    checked('resume completes every scheduled pose', second['completed_poses'] == second['required_poses'] and second['coverage_status'] == 'ALL_SCHEDULED_POSES_EVALUATED')
    checked('resume does not rewrite completed pose evidence', all(scan.digest(p) == h and Path(p).stat().st_mtime_ns == t for p, (h, t) in prior.items()))
    checked('zero-contact rest is retained without inventing source matches', second['rest_source']['actual_events_retained'] == 0 and all(c['shared_source_pair_occurrences'] == 0 and c['new_to_source_rest_pair_occurrences'] > 0 for c in second['clips']))
    checked('raw contacts include coplanar overlap at exact float32 keys', all(c['event_kinds'].get('coplanar_area_overlap', 0) >= 1 for c in second['clips']))
    checked('scan summary does not provide quality approval', second['quality_approval'] == 'NOT_PROVIDED')
    # Corruption is reported instead of silently resuming a damaged record.
    pose = scan.pose_key(plan['clips'][0], 0)
    target = scan.bundle_paths(output / 'run', pose)['contacts']
    preserved = target.read_bytes()
    scan.atomic_bytes(target, preserved + b'corruption')
    rejected = False
    try:
        scan.receipt_valid(output / 'run', pose, plan['identity'])
    except ValueError:
        rejected = True
    finally:
        scan.atomic_bytes(target, preserved)
    checked('resume rejects changed per-pose contact bytes', rejected)
    rejected = False
    try:
        scan.prepare(source, candidate, output / 'wrong-hash', source_hash, '0' * 64)
    except ValueError:
        rejected = True
    checked('wrong frozen candidate fingerprint is rejected', rejected)
    checked('fixture source and candidate bytes remain unchanged', scan.digest(source) == source_hash and scan.digest(candidate) == candidate_hash)
    final = {'scope': 'Two-triangle synthetic scan mechanics only; no character export or final-candidate scan',
             'quality_approval': 'NOT_PROVIDED', 'checks': checks, 'checks_passed': len(checks),
             'source_sha256': source_hash, 'candidate_sha256': candidate_hash,
             'driver_sha256': scan.digest(Path(scan.__file__)), 'core_checks': core_checks,
             'schedule_pose_count': second['required_poses'], 'summary_sha256': scan.digest(output / 'run/summary.json')}
    scan.atomic_json(output / 'fixture-report.json', final)
    print(json.dumps({'mechanical_checks_passed': len(checks), 'report': str(output / 'fixture-report.json')}))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--out', type=Path, required=True)
    main(parser.parse_args().out)
