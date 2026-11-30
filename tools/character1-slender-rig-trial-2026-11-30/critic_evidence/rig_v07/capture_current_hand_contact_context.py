"""Read-only actual-v07 finite-footprint and externally exposed hand context."""
from pathlib import Path
from types import SimpleNamespace
import ast
import hashlib
import json
import os
import sys
import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / 'pipeline_tools/deps'))
from render_glb import GLB, render, sheet
os.environ['RIG_CRITIC_RASTER_LIBRARY'] = str(ROOT / 'pipeline_tools/source_identity_raster.so')
OUT = HERE / 'current_hand_contact_context'
OUT.mkdir(exist_ok=True)
SRC = ROOT / 'local_rig/character1-slender-rig-v07.glb'
SHA = '7b3f2a76b1a203133c0ef8a2d7bc978851c294c363c5781c4f6b5a6a3c72a61f'
digest = lambda p: hashlib.sha256(Path(p).read_bytes()).hexdigest()
assert digest(SRC) == SHA
m = GLB(SRC)

def extract_function(path, name):
    tree = ast.parse(path.read_text())
    fn = next(n for n in tree.body if isinstance(n, ast.FunctionDef) and n.name == name)
    scope = {'np': np}
    exec(compile(ast.Module(body=[fn], type_ignores=[]), str(path), 'exec'), scope)
    return scope[name]

finite = extract_function(ROOT / 'critic_evidence/rig_v05/review_pip_volume.py', 'finite')
first_hit = extract_function(ROOT / 'critic_evidence/rig_v05/capture_pip_exposed_views.py', 'first_hit')
prefix = json.loads((ROOT / 'evidence/rig_v07/early_hand_finite_context_01.json').read_text())
dirs = []
for elevation in [-75, -45, -15, 15, 45, 75]:
    for angle in range(-180, 180, 30):
        a, e = np.radians([angle, elevation])
        dirs.append((angle, elevation, np.array([np.sin(a)*np.cos(e), np.sin(e), np.cos(a)*np.cos(e)])))

cases = [
    ('Left-Index-root', 15, [.30, .40, .50, .60, .70]),
    ('Left-Middle-root', 9, [.90, 1.00, 1.100000023841858, 1.20, 1.30]),
    ('Right-Ring-wall', 0, [1.10, 1.133333333, 1.1666666269302368, 1.19, 1.2000000476837158]),
]
records = []
for label, case_id, times in cases:
    original = prefix['cases'][case_id]
    clip, t, pair = original['clip'], original['time_s'], original['pair']
    ai = next(i for i, a in enumerate(m.j['animations']) if a['name'] == clip)
    p, n = m.pose(ai, t)
    tr = p[m.faces]
    foc = tr[pair]
    f = {'a_to_b': finite(foc[0], foc[1]), 'b_to_a': finite(foc[1], foc[0])}
    minority = max(x.get('minority_side_m', 0) for x in f.values())
    assert abs(minority - original['maximum_minority_side_m']) < 2e-12
    lo, hi = tr.min(1), tr.max(1)
    bary = np.array([[1/3, 1/3, 1/3], [.8, .1, .1], [.1, .8, .1], [.1, .1, .8]])
    samples = np.concatenate([bary @ foc[0], bary @ foc[1]])
    visibility = []
    for angle, elevation, d in dirs:
        hits = [first_hit(tr, lo, hi, x, d) for x in samples]
        visibility.append({'angle': angle, 'elevation': elevation,
            'visible_count': sum(h is None for h in hits), 'hits': hits, 'direction': d.tolist()})
    ranked = sorted(visibility, key=lambda x: x['visible_count'], reverse=True)
    selected = [ranked[0]]
    for v in ranked[1:]:
        if np.dot(v['direction'], selected[0]['direction']) < np.cos(np.radians(45)):
            selected.append(v)
            break
    center = foc.mean((0, 1))
    captures = []
    for vi, v in enumerate(selected):
        files = []
        for time in times:
            pp, nn = m.pose(ai, time)
            # Follow only known Forward root travel for a local anatomical crop; actual pose remains unchanged.
            cc = center.copy()
            if clip == 'WalkForward':
                cc[2] += (time - t) * (.774193525314331 / 1.2000000476837158)
            proxy = SimpleNamespace(path=m.path, faces=m.faces, uv=m.uv, tex=m.tex,
                                    pose=lambda *a, P=pp, N=nn, **kw: (P, N))
            path = OUT / f'{label}-view{vi}-{time:.9f}.png'
            render(proxy, path, angle=v['angle'], elevation=v['elevation'], center=cc, span=.045,
                   size=(900, 900), caption=f'v07 {label} | {clip} {time:.6f}s | {v["angle"]}/{v["elevation"]} | {pair[0]}/{pair[1]}')
            files.append(path)
            captures.append({'path': str(path.relative_to(ROOT)), 'sha256': digest(path), 'time_s': time,
                             'angle': v['angle'], 'elevation': v['elevation'], 'center_m': cc.tolist(), 'span_m': .045})
        page = OUT / f'{label}-view{vi}-entry-peak-exit.jpg'
        sheet(files, page, columns=5, thumb=(500, 500))
        captures.append({'path': str(page.relative_to(ROOT)), 'sha256': digest(page), 'sheet': True})
    records.append({'label': label, 'clip': clip, 'witness_time_s': t, 'pair': pair,
                    'independent_finite_footprint': f, 'maximum_minority_side_m': minority,
                    'builder_result_reproduced': True, 'selected_views': selected,
                    'all_72_direction_visibility': visibility, 'captures': captures,
                    'camera_note': 'Fixed anatomical crop. Forward crop follows only declared rigid root travel; no geometry, floor or joint adjustment.'})
    print(json.dumps({'label': label, 'minority_mm': minority*1000,
                      'selected_views': [[v['angle'],v['elevation'],v['visible_count']] for v in selected]}), flush=True)

report = {'candidate': str(SRC.relative_to(ROOT)), 'candidate_sha256': SHA,
          'basis_report_sha256': digest(ROOT / 'evidence/rig_v07/early_hand_finite_context_01.json'),
          'cases': records, 'candidate_unchanged': digest(SRC) == SHA,
          'method_limits': 'Finite-footprint offsets quantify local signed surface excursion, not solid penetration depth. Eight barycentric points in each of 72 directions select exposed crops; this is not proof for every possible view. All original mesh triangles remain in each render. Texture rendering here is CPU diffuse diagnostic, not native PBR.',
          'visual_disposition': 'Pending independent inspection of the emitted images; no approval inferred from reproduction.'}
(OUT / 'capture-manifest.json').write_text(json.dumps(report, indent=2) + '\n')
print('MANIFEST', digest(OUT / 'capture-manifest.json'), flush=True)
