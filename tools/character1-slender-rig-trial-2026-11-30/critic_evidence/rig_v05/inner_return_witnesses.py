from pathlib import Path
import hashlib
import json
import sys
import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / 'pipeline_tools/deps'))
sys.path.insert(0, str(ROOT / 'pipeline_tools'))
from render_glb import GLB
from offline_transition_mixer import OfflineMixer

model = GLB(ROOT / 'local_rig/character1-slender-rig-v05.glb')
digest = hashlib.sha256(model.path.read_bytes()).hexdigest()
assert digest == '52898b634f51a273c98962fef30e7dfc6099b4b64e40ce1ab7eb697cd67bc838'
mixer = OfflineMixer(model)
ids = {a['name']: i for i, a in enumerate(model.j['animations'])}
names = [model.j['nodes'][j]['name'] for j in model.skin['joints']]
rest = model.pos.astype(np.float64)
cases = []
for t, edge in [(.2, [52858, 52859]), (.6, [51971, 52348])]:
    cases.append({'kind': 'clip', 'clip': 'Run', 'time': t, 'vertices': edge,
                  'positions': model.pose(ids['Run'], t)[0]})
for first, second, phase, t, edge in [
    ('Walk', 'Run', 0., .208333333333333, [53211, 53569]),
    ('Walk', 'Run', .5, .208333333333333, [51770, 51773]),
    ('Run', 'Walk', 0., .041666666666667, [51770, 51773]),
    ('Run', 'Walk', .5, .041666666666667, [53211, 53569]),
]:
    cases.append({'kind': 'blend', 'from': first, 'to': second, 'phase': phase,
                  'time': t, 'vertices': edge,
                  'positions': mixer.evaluate(first, second, phase, t)['positions']})
for case in cases:
    edge = case['vertices']
    positions = case.pop('positions')
    case['rest_positions'] = rest[edge].tolist()
    case['posed_positions'] = positions[edge].tolist()
    case['rest_length_m'] = float(np.linalg.norm(rest[edge[0]]-rest[edge[1]]))
    case['posed_length_m'] = float(np.linalg.norm(positions[edge[0]]-positions[edge[1]]))
    case['ratio'] = case['posed_length_m'] / case['rest_length_m']
    case['vertex_weights'] = [
        {names[j]: float(w) for j, w in zip(model.joints[v], model.weights[v]) if w > 0}
        for v in edge]
    case['incident_faces'] = np.flatnonzero(np.isin(model.faces, edge).sum(1) == 2).tolist()
record = {'candidate_sha256': digest,
          'source_static_copy_sha256': 'fb5ad2c0146b768908c5829c7520c8eba19f11bdf00afe0f31b463f0fef85929',
          'scope': 'Independently recomputed float64 edge metrics from frozen GLB. These are stretch measurements, not penetration depths.',
          'script_sha256': hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
          'cases': cases}
(HERE / 'inner-return-independent-witnesses.json').write_text(json.dumps(record, indent=2) + '\n')
print(json.dumps({'verified_cases': len(cases), 'candidate_sha256': digest}))
