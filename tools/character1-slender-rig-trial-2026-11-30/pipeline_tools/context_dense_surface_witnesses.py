#!/usr/bin/env python3
"""Finite-footprint context for retained exact-GLB contact witnesses, read-only."""
import os
for _key in ('OMP_NUM_THREADS', 'OPENBLAS_NUM_THREADS', 'MKL_NUM_THREADS'):
    os.environ[_key] = '1'
import argparse
import ast
import hashlib
import json
from pathlib import Path
import sys
import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
sys.path.insert(0, str(HERE / 'deps'))
sys.path.insert(0, str(HERE))
from render_glb import GLB
import triangle_collision as collision


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def main(args):
    helper = ROOT / 'critic_evidence/rig_v05/review_pip_volume.py'
    tree = ast.parse(helper.read_text())
    functions = [item for item in tree.body if isinstance(item, ast.FunctionDef) and item.name == 'finite']
    assert len(functions) == 1
    namespace = {'np': np}
    exec(compile(ast.Module(body=functions, type_ignores=[]), 'frozen_finite_footprint_helper', 'exec'), namespace)
    finite = namespace['finite']
    inputs = {str(p.resolve()): sha(p) for p in (args.glb, args.witnesses, helper, Path(__file__))}
    model = GLB(args.glb)
    supplied = json.loads(args.witnesses.read_text())
    assert sha(args.glb) == supplied['candidate_sha256']
    animations = {a['name']:i for i,a in enumerate(model.j['animations'])}
    skin_names = [model.j['nodes'][node]['name'] for node in model.skin['joints']]
    poses = {}
    records = []
    for witness in supplied['top_unique_pair_witnesses'][:args.limit]:
        key = (witness['clip'], witness['time_s'])
        if key not in poses:
            poses[key] = model.pose(animations[key[0]], key[1])[0]
        positions = poses[key]
        event = witness['event']
        pair = [event['face_a'], event['face_b']]
        found, stats = collision.narrow(positions, model.faces, np.asarray([pair]), np.ones(len(model.faces), dtype=bool))
        assert tuple(pair) in found, 'Stored event did not reproduce'
        current = found[tuple(pair)]
        assert abs(current['intersection_length_m'] - event['intersection_length_m']) < 1e-12
        a,b = positions[model.faces[pair]]
        ar,br = model.pos[model.faces[pair]].astype(float)
        contexts = {'a_to_b': finite(a,b), 'b_to_a': finite(b,a)}
        rest_contexts = {'a_to_b': finite(ar,br), 'b_to_a': finite(br,ar)}
        row = {'clip': key[0], 'time_s': key[1], 'pair': pair,
               'event': current, 'narrowphase_statistics': stats,
               'finite_projected_footprint': contexts,
               'maximum_minority_side_m': max(c.get('minority_side_m', 0.) for c in contexts.values()),
               'rest_finite_projected_footprint': rest_contexts,
               'shared_accessor_vertex_ids': np.intersect1d(model.faces[pair[0]], model.faces[pair[1]]).tolist(),
               'rest_face_positions_m': [ar.tolist(), br.tolist()],
               'posed_face_positions_m': [a.tolist(), b.tolist()],
               'skin': []}
        for face in pair:
            row['skin'].append({'face': face, 'vertices': [
                {'row': int(vertex), 'weights': {skin_names[int(joint)]: float(weight)
                    for joint,weight in zip(model.joints[vertex], model.weights[vertex]) if weight > 0}}
                for vertex in model.faces[face]]})
        records.append(row)
    assert all(sha(path) == digest for path,digest in inputs.items())
    report = {'status': 'BUILDER_FINITE_FOOTPRINT_CONTEXT_NOT_QUALITY_DISPOSITION',
              'candidate_sha256': sha(args.glb), 'input_sha256': inputs, 'cases': records,
              'method': 'Orthogonally project each triangle onto the other finite triangular footprint; clip in barycentric coordinates and retain signed supporting-plane range. Same finite() helper as the independent v06 waist/knee context.',
              'limits': ['Signed finite-footprint excursion and intersection-segment length are geometric context, not volumetric penetration depth.',
                         'No visible-defect or whole-hand clearance conclusion is inferred.',
                         'Witness selection follows an incomplete scan prefix; the full scan remains required.'],
              'inputs_unchanged': True, 'quality_approval': 'NOT_PROVIDED'}
    if args.out.exists():
        raise FileExistsError(args.out)
    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text(json.dumps(report, indent=2, allow_nan=False) + '\n')
    print(json.dumps([{'clip': r['clip'], 'time_s': r['time_s'], 'pair': r['pair'],
        'maximum_minority_side_mm': r['maximum_minority_side_m'] * 1000} for r in records], indent=2))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('glb', type=Path)
    parser.add_argument('witnesses', type=Path)
    parser.add_argument('--out', type=Path, required=True)
    parser.add_argument('--limit', type=int, default=20)
    main(parser.parse_args())
