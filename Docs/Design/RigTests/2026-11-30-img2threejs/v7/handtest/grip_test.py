#!/usr/bin/env python3
"""Havenline grip test on a REAL (unmodified) tool GLB. Spec: HAND_TEST_SPEC.md section 3.
Seats one hand on the tool handle and closes the digits until FIRST CONTACT with the handle:
 1. Tool frame: handle long axis (tool +Y) runs across the palm (Index1 -> Pinky1 joint line); the handle's side face
    (tool Z face) faces the palm. The tool keeps its file geometry; the only scale applied is the game's own mount scale
    (--scale, default 1 = file scale).
 2. Palm seat: the tool is moved along the palm normal and stopped at first contact (bisection to 0.01 mm): max palm
    penetration <= 0 mm at the seat.
 3. Digits (Index..Pinky, then Thumb) flex along the reference path (STRICT ratios) and each stops at the largest t with
    no hand vertex inside the handle (signed distance < 0), bisected to STEP/32; hand self-contact uses the fist rule.
 Reports per digit: stop cause, contact gap (min unsigned distance to the handle, mm); hand penetration into the handle
 (max mm, verts > 1 mm); palm gap; new hand self-intersections. Writes pose + tool transform relative to the Hand bone.
usage: grip_test.py <rigged.glb> <tool.glb> --side Right --grip-y -0.55 --scale 0.68,0.74,0.42 --out res.json"""
import sys, json, argparse, numpy as np
from scipy.spatial import cKDTree
ap = argparse.ArgumentParser(); ap.add_argument('glb'); ap.add_argument('tool'); ap.add_argument('--side', default='Right')
ap.add_argument('--grip-y', type=float, default=-0.55); ap.add_argument('--scale', default='1,1,1'); ap.add_argument('--out')
ap.add_argument('--measure', default='/workspace/warden-c1v4m/measure.py'); ap.add_argument('--roll', type=float, default=0.0); ap.add_argument('--path', default='80,95,60', help='MCP,PIP,DIP flexion at t=1 (default = fist path)')
g = ap.parse_args()
HERE = __file__.rsplit('/', 1)[0]
lib = {'__name__': 'lib'}; sys.argv = ['hand_test.py', g.glb, '--measure', g.measure]
exec(open(HERE + '/hand_test.py').read().split("if __name__ != '__main__'")[0], lib)
ns = {}; exec(open(g.measure).read().split('out={}')[0], ns)
names, P, F, dom, pose_verts, world, JN, meshnode = (lib[k] for k in ('names', 'P', 'F', 'dom', 'pose_verts', 'world', 'JN', 'meshnode'))
STRICT, STEP, FING = lib['STRICT'], lib['STEP'], lib['FING']; s = g.side
_m, _p, _d = (float(x) for x in g.path.split(',')); STRICT.update(MCP=_m, PIP=_p, DIP=_d)   # grip path (side_pose reads STRICT)
# ---- tool surface (file geometry x mount scale), dense samples with outward normals near the grip station
b, j, bin_ = ns['load'](g.tool); V = []; I = []; o = 0
for n in j['nodes']:
    if 'mesh' not in n: continue
    for pr in j['meshes'][n['mesh']]['primitives']:
        v = ns['acc'](j, bin_, pr['attributes']['POSITION']).astype(float); V.append(v); I.append(ns['acc'](j, bin_, pr['indices']).astype(np.int64).reshape(-1, 3) + o); o += len(v)
V = np.vstack(V) * np.array([float(x) for x in g.scale.split(',')]); I = np.vstack(I)
cy = V[I].mean(1)[:, 1]; sel = np.abs(cy - g.grip_y * float(g.scale.split(',')[1])) < 0.16; T = V[I[sel]]
cr = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); area = np.linalg.norm(cr, axis=1) / 2; nrm = cr / (2 * area[:, None] + 1e-15)
rng = np.random.default_rng(0); N = int(min(600000, area.sum() / (0.0007 ** 2)))
fi = rng.choice(len(T), N, p=area / area.sum()); r1 = np.sqrt(rng.random(N)); r2 = rng.random(N)
S = (1 - r1)[:, None] * T[fi, 0] + (r1 * (1 - r2))[:, None] * T[fi, 1] + (r1 * r2)[:, None] * T[fi, 2]; SN = nrm[fi]
gy = g.grip_y * float(g.scale.split(',')[1]); sec = S[np.abs(S[:, 1] - gy) < 0.004]
centre = np.array([sec[:, 0].mean(), gy, sec[:, 2].mean()]); sect = {'width_x_mm': round(float(np.ptp(sec[:, 0])) * 1000, 1), 'depth_z_mm': round(float(np.ptp(sec[:, 2])) * 1000, 1)}
tree = cKDTree(S)
def sdist(Xt):                     # signed distance of points (tool space) to the handle surface; < 0 = inside
    d, k = tree.query(Xt); return d * np.sign(np.einsum('ij,ij->i', Xt - S[k], SN[k]) + 1e-12)
# ---- hand frame at rest (mesh space)
inv = np.linalg.inv(world(meshnode, {}, {})); B = lambda n: inv @ world(JN[names.index(n)], {}, {})
hv = np.where(lib['hand_mask'](s))[0]; palm = np.where(dom == names.index(s + 'Hand'))[0]
j_i, j_p = B(f'{s}HandIndex1')[:3, 3], B(f'{s}HandPinky1')[:3, 3]; across = (j_p - j_i) / np.linalg.norm(j_p - j_i)
tip0 = P[dom == names.index(f'{s}HandMiddle3')].mean(0)
X1 = pose_verts(lib['side_pose'](s, {f: 0.3 for f in FING}, 0.0)); flex = X1[dom == names.index(f'{s}HandMiddle3')].mean(0) - tip0
pn = flex - across * (flex @ across); pn /= np.linalg.norm(pn)                  # palm (volar) normal
fwd = np.cross(pn, across)
# tool->mesh rotation: tool Y -> across, tool Z -> -pn (side face looks at the palm), tool X completes; optional roll about Y
R0 = np.c_[np.cross(across, -pn), across, -pn]
c, sn = np.cos(np.radians(g.roll)), np.sin(np.radians(g.roll)); Ry = np.array([[c, 0, sn], [0, 1, 0], [-sn, 0, c]]); R = R0 @ Ry
pal_c = P[palm].mean(0)
def to_tool(X, d): Xm = X - (pal_c + pn * d); return (Xm @ R) + centre        # mesh -> tool space for seat offset d
def hand_sd(X, d): return sdist(to_tool(X[hv], d))
SEAT_STANDOFF = 0.0005
import os
SEAT_BONES = [s + 'Hand'] + ([] if os.environ.get('SEAT', 'palm+thenar') == 'palm' else [f'{s}HandThumb1', f'{s}HandThumb2'])
seatv = np.where(np.isin(dom, [names.index(n) for n in SEAT_BONES]))[0]
lo, hi = 0.0, 0.4                                                              # seat: largest approach with no penetration
for _ in range(40):
    mid = (lo + hi) / 2; (hi := mid) if sdist(to_tool(P[seatv], mid)).min() > SEAT_STANDOFF else (lo := mid)
d_seat = hi                     # seat: palm + thenar (Hand, Thumb1, Thumb2 skin) stop SEAT_STANDOFF before first contact
# ---- digits: flex to first contact with the handle (or hand self-contact, fist rule)
t = {f: 0.0 for f in FING + ['Thumb']}; stop = {}
hmF = np.where(lib['hand_mask'](s)[F].all(1))[0]
def state(tt): X = pose_verts(lib['side_pose'](s, {f: tt[f] for f in FING}, tt['Thumb'])); return X
def ok(X):
    if hand_sd(X, d_seat).min() < 0: return False, 'handle'
    pr, dep = lib['drop_base'](s, *lib['isect'](X, hmF)); return (len(pr) == 0), 'self'
# thumb first clears the handle if the seated palm leaves it inside (extension, t < 0), then digits close
def advance(f):
    hi = round(t[f] + STEP, 4); tr = dict(t); tr[f] = hi; lim = 1.6 if f == 'Thumb' else 1.2
    good, why = ok(state(tr))
    if good:
        t[f] = hi
        if hi >= lim: stop[f] = {'cause': f'path end (t={lim}) without contact'}
        return
    lo = t[f]
    for _ in range(5):
        mid = round((lo + hi) / 2, 5); tr[f] = mid; gd, w2 = ok(state(tr))
        (lo := mid) if gd else (hi := mid); why = why if gd else w2
    t[f] = lo; stop[f] = {'cause': f'first contact ({why})', 't': lo}
while any(f not in stop for f in FING):        # fingers round-robin (no scissoring), then the thumb
    for f in FING:
        if f not in stop: advance(f)
while 'Thumb' not in stop: advance('Thumb')
X = state(t); sd = hand_sd(X, d_seat)
res = {'finger_path_MCP_PIP_DIP_at_t1': g.path, 'roll_deg': g.roll, 'tool': g.tool, 'tool_sha256': ns['hashlib'].sha256(b).hexdigest(), 'mount_scale': g.scale, 'grip_y_file': g.grip_y,
       'handle_section_at_grip': sect, 'side': s, 'seat_offset_mm': round(d_seat * 1000, 2),
       'hand_penetration_max_mm': round(float(max(0, -sd.min())) * 1000, 3), 'hand_verts_inside_gt_1mm': int((sd < -0.001).sum()),
       'hand_verts_inside_gt_0p5mm': int((sd < -0.0005).sum()), 'palm_gap_mm': round(float(np.abs(sd[np.isin(hv, palm)]).min()) * 1000, 3),
       'seat_contact_gap_mm (palm+thenar)': round(float(np.abs(sd[np.isin(hv, seatv)]).min()) * 1000, 3),
       'digits': {}}
for f in FING + ['Thumb']:
    vs = np.isin(hv, np.where(np.isin(dom, [names.index(f'{s}Hand{f}{k}') for k in (1, 2, 3)]))[0])
    res['digits'][f] = dict(stop[f], contact_gap_mm=round(float(np.abs(sd[vs]).min()) * 1000, 3), t=t[f])
pr, dep = lib['drop_base'](s, *lib['isect'](X, hmF)); res['new_hand_self_intersections'] = int(len(pr))
res['checks'] = {'no clipping: max <= 0.5 mm and 0 verts > 1 mm': res['hand_penetration_max_mm'] <= 0.5 and res['hand_verts_inside_gt_1mm'] == 0,
                 'palm/thenar seated: contact gap <= 1.0 mm': res['seat_contact_gap_mm (palm+thenar)'] <= 1.0,
                 'every digit in contact: gap <= 1.0 mm': all(v['contact_gap_mm'] <= 1.0 for v in res['digits'].values()),
                 'no new hand self-intersections': res['new_hand_self_intersections'] == 0}
res['PASS'] = all(res['checks'].values())
pose = lib['side_pose'](s, {f: t[f] for f in FING}, t['Thumb']); res['pose'] = pose
Tm = np.eye(4); Tm[:3, :3] = R; Tm[:3, 3] = pal_c + pn * d_seat - R @ centre            # tool -> mesh (inverse of to_tool)
res['tool_rel_to_hand_bone'] = (np.linalg.inv(B(f'{s}Hand')) @ Tm @ np.diag(list(np.array([float(x) for x in g.scale.split(',')])) + [1])).tolist()
res['tool_rel_bone'] = f'{s}Hand'
print(json.dumps({k: v for k, v in res.items() if k not in ('pose', 'tool_rel_to_hand_bone')}, indent=1))
if g.out: json.dump(res, open(g.out, 'w'), indent=1)
