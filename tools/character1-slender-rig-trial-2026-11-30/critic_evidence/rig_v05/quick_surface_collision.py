"""Critic-owned frozen-candidate failure screen. Does not edit the candidate."""
from pathlib import Path
import argparse
import gzip
import hashlib
import json
import sys
import time

import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / 'pipeline_tools/deps'))
sys.path.insert(0, str(ROOT / 'pipeline_tools'))
sys.path.insert(0, str(ROOT / 'recovered_checkpoint/pipeline_tools'))
from render_glb import GLB
import conservative_aabb
import full_surface_delta_scan as collision

parser = argparse.ArgumentParser()
parser.add_argument('candidate', type=Path)
parser.add_argument('sha256')
parser.add_argument('--transitions', action='store_true')
args = parser.parse_args()
assert hashlib.sha256(args.candidate.read_bytes()).hexdigest() == args.sha256
model = GLB(args.candidate)
previous = GLB(ROOT / 'local_rig/character1-slender-rig-v04.glb')
correspondence = (np.array_equal(model.pos, previous.pos)
                  and np.array_equal(model.faces, previous.faces))
if not correspondence:
    raise ValueError('Surface indices changed: remap frozen physical regions before this retest.')

out = HERE / ('collision_quick_with_transitions' if args.transitions else 'collision_quick')
out.mkdir(exist_ok=True)
face = model.faces
mask = np.ones(len(face), bool)
names = [model.j['nodes'][j].get('name', str(j)) for j in model.skin['joints']]
animations = {a['name']: i for i, a in enumerate(model.j['animations'])}
plan = json.loads((HERE / 'targeted-retest-plan.json').read_text())
cases = [{'kind': 'clip', 'clip': name, 'time': t}
         for name, t in plan['body_hand_collision_poses']]
if args.transitions:
    from offline_transition_mixer import OfflineMixer
    mixer = OfflineMixer(model)
    for first, second in [('Walk', 'Run'), ('Run', 'Walk')]:
        for phase in [0., .5]:
            cases.append({'kind': 'blend', 'clip': f'{first}_to_{second}_phase_{phase}',
                          'from': first, 'to': second, 'phase': phase, 'time': .125})

validation = collision.synthetic_checks()
(out / 'algorithm-validation.json').write_text(json.dumps(validation, indent=2) + '\n')


def region(fid):
    vertices = face[fid]
    p = model.pos[vertices]
    dense = np.zeros(len(names))
    np.add.at(dense, model.joints[vertices].reshape(-1),
              model.weights[vertices].reshape(-1) / 3)
    top = np.argsort(dense)[::-1][:7]
    return {'source_bounds': [p.min(0).tolist(), p.max(0).tolist()],
            'vertex_ids': vertices.tolist(),
            'source_triangle_positions': p.tolist(),
            'mean_influences': {names[i]: float(dense[i]) for i in top if dense[i] > .0001}}


summary = {'candidate_sha256': args.sha256,
           'previous_sha256': hashlib.sha256(previous.path.read_bytes()).hexdigest(),
           'full_surface_indices_and_rest_positions_exact_to_previous': correspondence,
           'scope': 'Whole current mesh at representative exact failure poses; not dense or continuous-time clearance.',
           'method': 'Conservative float64 AABB, both edge directions, coplanar clipping; shared-boundary-only events excluded.',
           'poses': []}
baseline = None
for case in cases:
    started = time.monotonic()
    name, t = case['clip'], case['time']
    if case['kind'] == 'clip':
        positions, _ = model.pose(None if name == 'Rest' else animations[name], t)
    else:
        positions = mixer.evaluate(case['from'], case['to'], case['phase'], t)['positions']
    pairs = conservative_aabb.proposals(positions, face, mask, eps=collision.EPS)
    events, stats = {}, {}
    print(json.dumps({'started': name, 'time': t, 'broadphase_pairs': len(pairs)}), flush=True)
    for offset in range(0, len(pairs), 30000):
        found, counters = collision.narrow(positions, face, pairs[offset:offset+30000], mask)
        events.update(found)
        for key, value in counters.items():
            stats[key] = stats.get(key, 0) + int(value)
    key = f'{name}-{t:.6f}'
    if baseline is None:
        baseline = events
    new = {pair: event for pair, event in events.items() if pair not in baseline}
    top = sorted((new or events).values(),
                 key=lambda event: (event['coplanar_overlap_area_m2'], event['intersection_length_m']),
                 reverse=True)[:40]
    for event in top:
        event['region_a'] = region(event['face_a'])
        event['region_b'] = region(event['face_b'])
    with gzip.open(out / (key + '-events.json.gz'), 'wt') as stream:
        json.dump(list(events.values()), stream)
    (out / (key + '-top-witnesses.json')).write_text(json.dumps(top, indent=2) + '\n')
    row = {**case, 'stats': stats, 'new_pair_ids_vs_rest': len(new),
           'maximum_new_intersection_segment_m': max((e['intersection_length_m'] for e in new.values()), default=0),
           'maximum_new_coplanar_area_m2': max((e['coplanar_overlap_area_m2'] for e in new.values()), default=0),
           'minimum_surface_y': float(positions[np.unique(face), 1].min()),
           'elapsed_s': time.monotonic() - started, 'witnesses': key + '-top-witnesses.json'}
    summary['poses'].append(row)
    (out / 'summary.json').write_text(json.dumps(summary, indent=2) + '\n')
    print(json.dumps(row), flush=True)

summary['candidate_hash_unchanged'] = hashlib.sha256(args.candidate.read_bytes()).hexdigest() == args.sha256
(out / 'summary.json').write_text(json.dumps(summary, indent=2) + '\n')
