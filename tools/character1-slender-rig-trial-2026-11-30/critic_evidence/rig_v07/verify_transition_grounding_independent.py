"""Read-only independent verification of the four frozen v07 mixer captures."""
from pathlib import Path
import hashlib, json, sys
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'pipeline_tools/deps'))
from render_glb import GLB

def sha(p):
    h = hashlib.sha256()
    with Path(p).open('rb') as f:
        for b in iter(lambda: f.read(8 << 20), b''):
            h.update(b)
    return h.hexdigest()

candidate = ROOT / 'local_rig/character1-slender-rig-v07.glb'
g = GLB(candidate)
expected = '7b3f2a76b1a203133c0ef8a2d7bc978851c294c363c5781c4f6b5a6a3c72a61f'
assert sha(candidate) == expected
ref = np.unique(g.faces)
names = np.array([g.j['nodes'][i]['name'] for i in g.skin['joints']])
sole_joints = np.isin(names, [f'{j}.{s}' for s in ('L','R') for j in ('Foot','Toe','ToeEnd')])
mass = np.sum(np.where(sole_joints[g.joints], g.weights, 0), axis=1)
sole = ref[mass[ref] >= .5]
manifest = json.loads((ROOT / 'evidence/rig_v07/transitions/grounded/manifest.json').read_text())
floor = float(manifest['floorY'])
a = float(manifest['smoothingHalfWidthMetres'])
assert len(sole) == 12714
result = {'candidate_sha256': expected, 'script_sha256': sha(__file__), 'sole_candidate_count': len(sole),
          'method': 'Reconstruct sole membership from serialized skin, independently recompute every common lift and check all saved float64 pose rows.',
          'scope': 'Four declared offline cases only. No new collision scan, continuous-time guarantee, engine integration or arbitrary-transition approval.',
          'cases': []}
for case in manifest['cases']:
    name = case['directory']
    rp = ROOT / 'evidence/rig_v07/transitions/raw' / name / 'poses_float64.npz'
    gp = ROOT / 'evidence/rig_v07/transitions/grounded' / name / 'grounded_poses_float64.npz'
    assert sha(rp) == case['rawArchiveSha256']
    assert sha(gp) == case['correctedArchiveSha256']
    with np.load(rp) as raw, np.load(gp) as grounded:
        assert np.array_equal(raw['referenced_vertex_indices'], ref)
        assert np.array_equal(grounded['sole_candidate_indices'], sole)
        p, q = raw['positions'], grounded['positions']
        minima = p[:, sole, 1].min(axis=1)
        x = floor - minima
        lift = np.where(x <= -a, 0, np.where(x >= a, x, (x+a)**2 / (4*a)))
        assert np.array_equal(lift, grounded['ground_lift_y'])
        expected_p = p.copy(); expected_p[:,:,1] += lift[:,None]
        assert np.array_equal(q, expected_p)
        unchanged = [k for k in raw.files if k not in ('positions','global_matrices')]
        for key in unchanged:
            assert np.array_equal(raw[key], grounded[key]), key
        parent = np.repeat(np.eye(4)[None,:,:], len(lift), axis=0)
        parent[:,1,3] = lift
        assert np.array_equal(parent, grounded['presentation_parent_matrices'])
        projected = parent[:,None,:,:] @ raw['global_matrices']
        assert np.array_equal(projected, grounded['global_matrices'])
        endpoints = np.flatnonzero(np.isclose(raw['elapsed_times'], 0, atol=1e-14) | np.isclose(raw['elapsed_times'], .2, atol=1e-14))
        assert len(endpoints) == 2 and np.all(lift[endpoints] == 0)
        corrected_min = float((q[:,ref,1] - floor).min())
        assert corrected_min >= -2e-15
        common_residual = float(np.max(np.abs((q-p) - np.array([0.,1.,0.])[None,None,:] * lift[:,None,None])))
        r = {'case': name, 'raw_sha256': sha(rp), 'grounded_sha256': sha(gp), 'poses': len(lift),
             'raw_minimum_floor_m': float((p[:,ref,1] - floor).min()),
             'grounded_minimum_floor_m': corrected_min, 'maximum_lift_m': float(lift.max()),
             'endpoint_lifts_m': lift[endpoints].tolist(), 'common_translation_roundoff_residual_m': common_residual,
             'exact_recomputed_positions': True, 'exact_recomputed_lifts': True,
             'exact_unchanged_arrays': unchanged, 'exact_global_parent_application': True, 'pass': True}
        result['cases'].append(r)
        print(json.dumps({k:r[k] for k in ('case','poses','maximum_lift_m','grounded_minimum_floor_m','pass')}), flush=True)
result['poses_checked'] = sum(c['poses'] for c in result['cases'])
result['mechanical_pass'] = True
result['quality_approval'] = 'NOT_GIVEN_BY_THIS_MECHANICAL_CHECK'
out = ROOT / 'critic_evidence/rig_v07/transition-grounding-independent-verification.json'
out.write_text(json.dumps(result, indent=2)+'\n')
print(str(out), sha(out), flush=True)
