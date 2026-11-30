#!/usr/bin/env python3
"""Havenline hand test (reference = contact-limited fist, Kaleb decision 2026-11-30). Spec: HAND_TEST_SPEC.md (same folder).
Self-contained: parses the GLB with Warden's measure.py loader (load/acc), CPU linear-blend skinning, no Blender/Godot.
usage: hand_test.py <rigged.glb> [--measure /path/to/measure.py] [--pose poses.json:key] [--out result.json]
Pose convention: bone local rotation = rest_rotation (glTF node) * R(local axis, deg), applied in list order."""
import sys, json, argparse, numpy as np
from scipy.spatial import cKDTree
from scipy.spatial.transform import Rotation as R
ap = argparse.ArgumentParser(); ap.add_argument('glb'); ap.add_argument('--measure', default='/workspace/warden-c1v4m/measure.py')
ap.add_argument('--pose'); ap.add_argument('--out'); ap.add_argument('--grid', action='store_true'); ap.add_argument('--baseline', help='hand_test result json of the v4 GLB (stretch regression reference)')
a = ap.parse_args()
ns = {}; exec(open(a.measure).read().split('out={}')[0], ns)          # Warden's GLB parser: load(), acc()
# ---- REFERENCE FIST (spec section 2). Angles in degrees about each bone's local X (flexion); Pinky1 also Z (spread 0).
FING = ['Index', 'Middle', 'Ring', 'Pinky']
REF = {'MCP': 60, 'PIP': 85, 'DIP': 55, 'Thumb1': 30, 'Thumb2': 35, 'Thumb3': 35}
STRICT_SUPERSEDED = {'MCP': [80, 82, 84, 86], 'PIP': 95, 'DIP': 60, 'Thumb': [25, 35, 35]}
STRICT = {'MCP': 80, 'PIP': 95, 'DIP': 60, 'Thumb1': 25, 'Thumb2': 35, 'Thumb3': 35}   # flexion path direction (= strict fist ratios)
STEP = 0.05                                                                            # path parameter step (bisected to STEP/32)
TH = {'contact_gap_mm': 1.0, 'penetration_mm': 0.5, 'deep_mm': 1.0, 'max_deep': 0}
# stretch reference (HAND_TEST_SPEC.md s.4): v4 STRICT fist (38224cd6, rig_table_v3_v4_v5.md). Rest pose = 1.000 by definition.
V4_STRICT = {'Left': {'max_stretch': 3.732, 'p99_stretch': 2.116}, 'Right': {'max_stretch': 3.365, 'p99_stretch': 2.122}}
def ref_pose(ref=REF):
    p = {}
    for s in ('Left', 'Right'):
        for f in FING:
            p[f'{s}Hand{f}1'] = [['x', ref['MCP']]]; p[f'{s}Hand{f}2'] = [['x', ref['PIP']]]; p[f'{s}Hand{f}3'] = [['x', ref['DIP']]]
        for k in (1, 2, 3): p[f'{s}HandThumb{k}'] = [['x', ref[f'Thumb{k}']]]
    return p
b, j, bin_ = ns['load'](a.glb); acc = lambda i: ns['acc'](j, bin_, i).astype(np.float64)
skin = j['skins'][0]; JN = skin['joints']; names = [j['nodes'][i]['name'].split(':')[-1].replace('mixamorig_', '') for i in JN]
IBM = acc(skin['inverseBindMatrices']).reshape(-1, 4, 4).transpose(0, 2, 1)
parent = {c: i for i, n in enumerate(j['nodes']) for c in n.get('children', [])}
meshnode = [i for i, n in enumerate(j['nodes']) if 'mesh' in n and 'skin' in n][0]
pr = j['meshes'][j['nodes'][meshnode]['mesh']]['primitives'][0]
P = acc(pr['attributes']['POSITION']); Jt = acc(pr['attributes']['JOINTS_0']).astype(int); W = acc(pr['attributes']['WEIGHTS_0'])
W /= W.sum(1, keepdims=True); F = acc(pr['indices']).astype(np.int64).reshape(-1, 3)
def local(i, ov):
    n = j['nodes'][i]
    if 'matrix' in n: return np.array(n['matrix']).reshape(4, 4).T
    q = R.from_quat(n.get('rotation', [0, 0, 0, 1]))
    if i in ov:
        for ax, deg in ov[i]: q = q * R.from_euler(ax, deg, degrees=True)
    M = np.eye(4); M[:3, :3] = q.as_matrix() * np.array(n.get('scale', [1, 1, 1])); M[:3, 3] = n.get('translation', [0, 0, 0]); return M
def world(i, ov, c):
    if i not in c: c[i] = (world(parent[i], ov, c) if i in parent else np.eye(4)) @ local(i, ov)
    return c[i]
def pose_verts(pose):
    ov = {JN[names.index(k)]: v for k, v in pose.items()}; c = {}
    inv = np.linalg.inv(world(meshnode, ov, c)); JM = np.stack([inv @ world(jn, ov, c) @ IBM[k] for k, jn in enumerate(JN)])
    Ph = np.c_[P, np.ones(len(P))]; X = np.zeros_like(P)
    for k in range(4): X += W[:, k:k + 1] * np.einsum('nij,nj->ni', JM[Jt[:, k]], Ph)[:, :3]
    return X
dom = Jt[np.arange(len(P)), W.argmax(1)]
_, weld = np.unique(np.round(P / 1e-6).astype(np.int64), axis=0, return_inverse=True); weld = weld.ravel()
def hand_mask(s): return np.isin(dom, [i for i, n in enumerate(names) if n.startswith(s + 'Hand')])
def isect(X, faces):
    T = X[F[faces]]; C = T.mean(1); rad = np.linalg.norm(T - C[:, None], axis=2).max(1)
    pairs = cKDTree(C).query_pairs(2 * rad.max(), output_type='ndarray')
    if len(pairs) == 0: return np.zeros((0, 2), int), np.zeros(0)
    p, q = pairs[:, 0], pairs[:, 1]; k = np.linalg.norm(C[p] - C[q], axis=1) <= rad[p] + rad[q]; p, q = p[k], q[k]
    Wf = weld[F[faces]]; adj = np.zeros(len(p), bool)
    for u in range(3):
        for v in range(3): adj |= Wf[p, u] == Wf[q, v]
    p, q = p[~adj], q[~adj]
    def hits(ta, tb):
        h = np.zeros(len(ta), bool); v0 = tb[:, 0]; e1 = tb[:, 1] - v0; e2 = tb[:, 2] - v0
        for u in range(3):
            o = ta[:, u]; d = ta[:, (u + 1) % 3] - o; hv = np.cross(d, e2); det = np.einsum('ij,ij->i', e1, hv); ok = np.abs(det) > 1e-14
            iv = np.where(ok, 1 / np.where(ok, det, 1), 0); s_ = o - v0; uu = iv * np.einsum('ij,ij->i', s_, hv); qq = np.cross(s_, e1)
            vv = iv * np.einsum('ij,ij->i', d, qq); t = iv * np.einsum('ij,ij->i', e2, qq); e = 1e-6
            h |= ok & (uu > e) & (vv > e) & (uu + vv < 1 - e) & (t > e) & (t < 1 - e)
        return h
    hit = hits(T[p], T[q]) | hits(T[q], T[p]); p, q = p[hit], q[hit]
    # depth of a pair (crossing amount): for triangle B against A's plane, B's vertices lie on both sides; B's crossing =
    # the smaller of (deepest vertex on the + side, deepest on the - side). Pair depth = min(B vs A, A vs B). Orientation-free.
    def side_depth(A, B):
        n = np.cross(A[:, 1] - A[:, 0], A[:, 2] - A[:, 0]); n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-12
        d = np.einsum('nkj,nj->nk', B - A[:, None, 0], n); return np.minimum(np.clip(d.max(1), 0, None), np.clip(-d.min(1), 0, None))
    dep = np.minimum(side_depth(T[p], T[q]), side_depth(T[q], T[p])) * 1000
    return np.stack([faces[p], faces[q]], 1), dep
E = np.unique(np.sort(np.vstack([weld[F[:, [0, 1]]], weld[F[:, [1, 2]]], weld[F[:, [2, 0]]]]), 1), axis=0); E = E[E[:, 0] != E[:, 1]]
rep = np.zeros(weld.max() + 1, int); rep[weld] = np.arange(len(P)); Ev = rep[E]; L0 = np.linalg.norm(P[Ev[:, 0]] - P[Ev[:, 1]], axis=1)
def side_pose(s, tf, tt):
    p = {}
    for f in FING:
        t = tf[f]; p[f'{s}Hand{f}1'] = [['x', STRICT['MCP'] * t]]; p[f'{s}Hand{f}2'] = [['x', STRICT['PIP'] * t]]; p[f'{s}Hand{f}3'] = [['x', STRICT['DIP'] * t]]
    for k in (1, 2, 3): p[f'{s}HandThumb{k}'] = [['x', STRICT[f'Thumb{k}'] * tt]]
    return p
def tri_gap_mm(X, fa, fb, n=6):
    """approx. distance between two triangles: barycentric samples of each vs the other's vertices/plane (mm)."""
    best = 1e9
    for A, B in ((X[F[fa]], X[F[fb]]), (X[F[fb]], X[F[fa]])):
        w = np.array([(i / n, j / n, 1 - i / n - j / n) for i in range(n + 1) for j in range(n + 1 - i)])
        pts = w @ A; nrm = np.cross(B[1] - B[0], B[2] - B[0]); nrm /= np.linalg.norm(nrm) + 1e-12
        proj = pts - np.outer((pts - B[0]) @ nrm, nrm); M = np.c_[B[1] - B[0], B[2] - B[0]]
        uv = np.linalg.lstsq(M, (proj - B[0]).T, rcond=None)[0].T; inside = (uv >= 0).all(1) & (uv.sum(1) <= 1)
        d = np.where(inside, np.abs((pts - B[0]) @ nrm), np.linalg.norm(pts[:, None] - B[None], axis=2).min(1))
        best = min(best, float(d.min()))
    return best * 1000
def contact_fist():
    """Spec section 2 (contact-limited fist). Digits Index, Middle, Ring, Pinky advance round-robin along STRICT by STEP; the
    thumb advances afterwards. A digit stops at FIRST CONTACT: the largest t (bisected to BISECT) at which the whole hand has
    no intersecting triangle pair that is not already present in the rest pose. The pair that appears just past t is the
    contact; its gap at the stop is reported (must be <= contact_gap_mm). A digit that reaches t=1 without contact stops."""
    pose = {}; log = {}
    lab = lambda s, fc: names[np.bincount(dom[F[fc]]).argmax()].replace(s + 'Hand', '') or 'Palm'
    for s in ('Left', 'Right'):
        hm = hand_mask(s); faces = np.where(hm[F].all(1))[0]
        t = {f: 0.0 for f in FING + ['Thumb']}; stop = {}
        def new_pairs(tt):
            tf = {f: tt[f] for f in FING}; X = pose_verts(side_pose(s, tf, tt['Thumb'])); pr, dep = drop_base(s, *isect(X, faces)); return X, pr, dep
        order = FING + ['Thumb']
        active = list(FING)
        while active or 'Thumb' not in stop:
            if not active: active = ['Thumb']
            for f in list(active):
                hi = round(min(1.0, t[f] + STEP), 4); trial = dict(t); trial[f] = hi
                X, pr, dep = new_pairs(trial)
                if len(pr) == 0:
                    t[f] = hi
                    if hi >= 1.0: stop[f] = {'cause': 'path end (t=1, no contact)'}; active.remove(f)
                    continue
                lo = t[f]
                for _ in range(5):            # bisect to STEP/32
                    mid = round((lo + hi) / 2, 5); trial[f] = mid; Xm, prm, _ = new_pairs(trial)
                    if len(prm) == 0: lo = mid
                    else: hi = mid; X, pr, dep = Xm, prm, _
                t[f] = lo; trial[f] = lo; X0, _, _ = new_pairs(trial)
                i = int(np.argmax(dep)); fa, fb = pr[i]
                stop[f] = {'cause': 'first contact', 'contact': f'{lab(s, fa)}-{lab(s, fb)}', 'contact_kind':
                           ('same-digit crease' if lab(s, fa)[:-1] == lab(s, fb)[:-1] and lab(s, fa) != 'Palm' else 'between surfaces'),
                           'gap_at_stop_mm': round(tri_gap_mm(X0, fa, fb), 3), 't': lo}
                active.remove(f)
        pose.update(side_pose(s, {f: t[f] for f in FING}, t['Thumb']))
        log[s] = {'t': t, 'stop': stop, 'angles_deg': {f: [round(STRICT['MCP'] * t[f], 1), round(STRICT['PIP'] * t[f], 1), round(STRICT['DIP'] * t[f], 1)] for f in FING} |
                  {'Thumb': [round(STRICT[f'Thumb{k}'] * t['Thumb'], 1) for k in (1, 2, 3)]}}
    return pose, log
BASE = {}
def base_pairs(s):
    if s not in BASE:
        hm = hand_mask(s); faces = np.where(hm[F].all(1))[0]; pr, _ = isect(P.copy(), faces); BASE[s] = set(map(tuple, np.sort(pr, 1).tolist()))
    return BASE[s]
def drop_base(s, pairs, dep):
    if not len(pairs): return pairs, dep
    k = np.array([tuple(x) not in base_pairs(s) and rest_gap(*x) > TH['contact_gap_mm'] for x in np.sort(pairs, 1).tolist()])
    return pairs[k], dep[k]
RG = {}
def rest_gap(fa, fb):
    # surfaces already in contact in the rest pose (gap <= contact_gap_mm) are not a NEW contact
    if (fa, fb) not in RG: RG[(fa, fb)] = tri_gap_mm(P, fa, fb)
    return RG[(fa, fb)]
def evaluate(pose):
    X = pose_verts(pose); res = {}
    L = np.linalg.norm(X[Ev[:, 0]] - X[Ev[:, 1]], axis=1)
    for s in ('Left', 'Right'):
        hm = hand_mask(s); faces = np.where(hm[F].all(1))[0]; pairs, dep = drop_base(s, *isect(X, faces))
        em = hm[Ev[:, 0]] & hm[Ev[:, 1]] & (L0 > 2e-4); r = L[em] / L0[em]
        lab = lambda f: names[np.bincount(dom[F[f]]).argmax()].replace(s + 'Hand', '') or 'Palm'
        # contact check: each fingertip (distal-dominant verts) to palm (Hand-dominant verts) or thumb, min gap
        palm = np.where(dom == names.index(s + 'Hand'))[0]; tree = cKDTree(X[palm]); gaps = {}
        for f in FING:
            tip = np.where(dom == names.index(f'{s}Hand{f}3'))[0]; gaps[f] = round(float(tree.query(X[tip])[0].min() * 1000), 1)
        bypair = {}
        for (fa, fb), d in zip(pairs, dep):
            k = '-'.join(sorted((lab(fa), lab(fb)))); bypair.setdefault(k, []).append(float(d))
        res[s] = {'rest_pose_baseline_pairs_excluded': len(base_pairs(s)), 'intersecting_pairs': int(len(pairs)), 'max_depth_mm': round(float(dep.max()), 2) if len(dep) else 0.0,
                  'pairs_deeper_than_0p5mm': int((dep > TH['penetration_mm']).sum()), 'pairs_deeper_than_1mm': int((dep > TH['deep_mm']).sum()),
                  'by_part': {k: {'pairs': len(v), 'max_depth_mm': round(max(v), 2)} for k, v in sorted(bypair.items(), key=lambda kv: -len(kv[1]))},
                  'max_stretch': round(float(r.max()), 3), 'max_stretch_edge': [names[dom[v]] for v in Ev[em][int(np.argmax(r))]] + [round(float(L0[em][int(np.argmax(r))] * 1000), 2)], 'p99_stretch': round(float(np.percentile(r, 99)), 3),
                  'fingertip_to_palm_gap_mm': gaps}
        g = res[s]
        g['no_clipping'] = bool((g['max_depth_mm'] <= TH['penetration_mm']) and g['pairs_deeper_than_1mm'] <= TH['max_deep'])
    return res
if '--path' in sys.argv[0:0] or a.out=='PATH':
    for t in [0.6,0.7,0.8,0.9,1.0,1.1,1.2]:
        rr={'MCP':80*t,'PIP':95*t,'DIP':60*t,'Thumb1':25*t,'Thumb2':35*t,'Thumb3':35*t}; e=evaluate(ref_pose(rr))
        print(t,{s:(e[s]['intersecting_pairs'],e[s]['max_depth_mm'],e[s]['fingertip_to_palm_gap_mm'],list(e[s]['by_part'].items())[:3]) for s in e},flush=True)
    sys.exit()
if a.grid:
    import itertools
    for mcp, pip, dip in itertools.product([55, 60, 65], [75, 80, 85, 90], [45, 55]):
        rr = dict(REF, MCP=mcp, PIP=pip, DIP=dip); e = evaluate(ref_pose(rr))
        print(mcp, pip, dip, {s: (e[s]['intersecting_pairs'], e[s]['max_depth_mm'], e[s]['pairs_deeper_than_pen_mm'], max(e[s]['fingertip_to_palm_gap_mm'].values())) for s in e}, flush=True)
    sys.exit()
if __name__ != '__main__': raise SystemExit
stoplog = None
if a.pose: f, k = a.pose.rsplit(':', 1); pose = json.load(open(f))[k]
else: pose, stoplog = contact_fist()
out = {'glb': a.glb, 'glb_sha256': ns['hashlib'].sha256(b).hexdigest(), 'measure_py': a.measure, 'reference_fist': 'contact-limited (spec section 2)', 'strict_path': STRICT, 'step': STEP, 'stop_log': None,
       'thresholds': TH, 'pose_used': a.pose or 'REF (spec section 2)', 'tris': int(len(F)), 'verts': int(len(P)), 'result': evaluate(pose)}
out['stop_log'] = stoplog; out['pose'] = pose
base = json.load(open(a.baseline))['result'] if a.baseline else None
for sd in ('Left', 'Right'):
    g = out['result'][sd]; chk = {'no_clipping (max depth <= 0.5 mm, 0 pairs > 1 mm)': g['no_clipping']}
    if stoplog:
        gaps = [v['gap_at_stop_mm'] for v in stoplog[sd]['stop'].values() if 'gap_at_stop_mm' in v]
        chk['contact gap at every stop <= 1.0 mm'] = bool(all(x <= TH['contact_gap_mm'] for x in gaps))
    chk['max stretch <= v4 strict fist'] = bool(g['max_stretch'] <= V4_STRICT[sd]['max_stretch'])
    chk['p99 stretch <= v4 strict fist'] = bool(g['p99_stretch'] <= V4_STRICT[sd]['p99_stretch'])
    g['stretch_reference'] = {'rest_pose': {'max_stretch': 1.0, 'p99_stretch': 1.0}, 'v4_strict_fist': V4_STRICT[sd]}
    if base: g['stretch_reference']['v4_same_test_info_only'] = {'max_stretch': base[sd]['max_stretch'], 'p99_stretch': base[sd]['p99_stretch']}
    g['checks'] = chk; g['PASS'] = all(chk.values())
out['PASS'] = all(out['result'][s]['PASS'] for s in ('Left', 'Right'))
print(json.dumps(out, indent=1))
if a.out: json.dump(out, open(a.out, 'w'), indent=1)
