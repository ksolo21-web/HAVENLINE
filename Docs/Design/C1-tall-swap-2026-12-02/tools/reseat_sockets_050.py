"""Re-seat the four Coat A grips at Forge's uniform TOOL_SCALE 0.50 (axe-meshy, pickaxe-meshy ~0.95 m) and express them
in Character1CoatA190 Hand.L/Hand.R axes.
 - axe_L, pick_L, pick_R: v6 grip_test2.py re-run at --scale 0.5 on the v11 hero rig (first-contact palm seat + digit closure),
   hand centre kept at the approved palm-centre-from-butt distance in metres (v11 socket_offsets.json).
 - axe_R: grip_test2 run hung twice -> analytic rescale of the approved v11 socket: same palm-centre-from-butt distance (m),
   same hand-space handle point, handle axis pushed off the palm by the handle-radius change.
 rel_new = inverse(HandNew_rest_world) @ HandV11_rest_world @ rel_mixamo   (glTF axes, metres, rest pose)
usage: reseat_sockets_050.py v11_rig.glb Character1CoatA190.glb v11_socket_offsets.json grips_dir axe-meshy.glb out.json"""
import json, sys, numpy as np
sys.path.insert(0, '/workspace/c1-tall-swap')
exec(open('/workspace/c1-tall-swap/rest.py').read().split("j=load(sys.argv[1])")[0])
exec(open('/workspace/c1-tall-swap/skinread.py').read().split('for p in sys.argv')[0])
from scipy.spatial.transform import Rotation as R
def rest_world(path):
    j = load(path); nodes = j['nodes']; parent = {}
    for i, n in enumerate(nodes):
        for c in n.get('children', []): parent[c] = i
    def world(i):
        M = local(nodes[i])
        while i in parent: i = parent[i]; M = local(nodes[i]) @ M
        return M
    return {nodes[i]['name']: world(i) for i in j['skins'][0]['joints']}
v11, new_, v11sock, gdir, axe, out = sys.argv[1:7]
B = rest_world(v11); N = rest_world(new_); S = json.load(open(v11sock)); SNEW = 0.50
jt, bt = glb(axe); V = np.vstack([acc(jt, bt, p['attributes']['POSITION']) for m in jt['meshes'] for p in m['primitives']]).astype(float)
butt = V[:, 1].min()
def section(y):  # handle axis point + mean radius (file units) at file height y
    q = V[np.abs(V[:, 1] - y) < 0.01]; q = q[np.abs(q[:, 0] - np.median(q[:, 0])) < 0.12 / 0.447 * 0.5]
    c = np.array([np.median(q[:, 0]), y, np.median(q[:, 2])]); return c, np.median(np.linalg.norm((q - c)[:, [0, 2]], axis=1))
res = {}
for key, gfile in (('axemeshy_L', 'axe_L'), ('axemeshy_R', None), ('pickaxemeshy_L', 'pick_L'), ('pickaxemeshy_R', 'pick_R')):
    e = S[key]; side = 'L' if e['hand_bone'] == 'LeftHand' else 'R'
    old = B['mixamorig:%sHand' % ('Left' if side == 'L' else 'Right')]; new = N['Hand.' + side]
    if gfile:
        g = json.load(open(f'{gdir}/{gfile}.json')); rel = np.array(g['tool_rel_to_hand_bone']); how = f'grip_test2 --scale 0.5 --grip-y {g["grip_y_file"]}'
        qa = {k: g[k] for k in ('seat_offset_mm', 'hand_penetration_max_mm', 'hand_verts_inside_gt_1mm', 'palm_gap_mm', 'new_hand_self_intersections')}
        qa['digit_contact_gap_mm'] = {k: v.get('contact_gap_mm') for k, v in g['digits'].items()}; qa['checks'] = g['checks']
    else:
        r0 = np.array(e['rel_matrix_bone_local_4x4_row_major']); s0 = e['uniform_scale_world']; d = e['palm_centre_from_butt_cm'] / 100
        c0, rad0 = section(butt + d / s0); c1, rad1 = section(butt + d / SNEW)
        Rm = r0[:3, :3] / s0; h = r0[:3, :3] @ c0 + r0[:3, 3]
        ax = Rm @ np.array([0, 1, 0.]); n = -h - np.dot(-h, ax) * ax; n /= np.linalg.norm(n)
        dr = rad1 * SNEW - rad0 * s0
        rel = np.eye(4); rel[:3, :3] = Rm * SNEW; rel[:3, 3] = (h - n * dr) - Rm * SNEW @ c1
        how = f'analytic rescale of v11 socket (palm centre {d*100:.1f} cm from butt kept; radius change {dr*1000:+.2f} mm off the palm)'
        qa = {'note': 'contact NOT re-measured (grip_test2 hung twice); expected palm gap within the radius-model error, ~1-2 mm'}
    rn = np.linalg.inv(new) @ old @ rel
    sc = np.linalg.norm(rn[:3, :3], axis=0); q = R.from_matrix(rn[:3, :3] / sc).as_quat()
    res[key] = {'tool': e['tool'], 'hand_bone': 'Hand.' + side, 'uniform_scale': SNEW, 'tool_length_m': round(1.903 * SNEW, 3),
                'palm_centre_from_butt_cm': e['palm_centre_from_butt_cm'],
                'rel_matrix_bone_local_4x4_row_major': np.round(rn, 6).tolist(), 'position_m_in_bone_axes': np.round(rn[:3, 3], 5).tolist(),
                'rotation_quat_xyzw': np.round(q, 6).tolist(), 'scale_check': np.round(sc, 6).tolist(), 'method': how, 'contact': qa}
json.dump({'note': __doc__, 'bone_space': 'Character1CoatA190.glb Hand.L / Hand.R rest axes; in-game hand-bone world scale 0.9992 (model 1.90/1.9016)',
           'previous': 'c660623a socket_offsets at Compass scales 0.446644 / 0.515017 (superseded)', 'sockets': res}, open(out, 'w'), indent=1)
for k, v in res.items(): print(k, v['position_m_in_bone_axes'], v['rotation_quat_xyzw'], v['scale_check'], v['method'][:60])
