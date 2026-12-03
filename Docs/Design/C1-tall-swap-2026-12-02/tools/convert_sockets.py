"""Re-express the v6/v11 Coat A grip sockets (mixamorig hand axes) in the Character1CoatA190 Hand.L/Hand.R axes.
rel_new = inverse(HandNew_rest_world) @ HandOld_rest_world @ rel_old   (glTF/Godot axes, metres, rest pose)"""
import json, sys, numpy as np
sys.path.insert(0, '/workspace/c1-tall-swap')
exec(open('/workspace/c1-tall-swap/rest.py').read().split("j=load(sys.argv[1])")[0])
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
v7, v11, new_, src_json, out = sys.argv[1:6]
A = rest_world(v7); B = rest_world(v11); N = rest_world(new_)
for s in ('Left', 'Right'):
    d = np.abs(A['mixamorig:%sHand' % s] - B['mixamorig:%sHand' % s]).max(); print('v7 vs v11 hand rest max diff', s, d)
S = json.load(open(src_json)); res = {}
for k, e in S.items():
    side = 'L' if e['hand_bone'] == 'LeftHand' else 'R'
    old = B['mixamorig:%sHand' % ('Left' if side == 'L' else 'Right')]; new = N['Hand.' + side]
    rel = np.array(e['rel_matrix_bone_local_4x4_row_major'])
    rn = np.linalg.inv(new) @ old @ rel
    sc = np.linalg.norm(rn[:3, :3], axis=0); q = R.from_matrix(rn[:3, :3] / sc).as_quat()
    res[k] = {'tool': e['tool'], 'hand_bone': 'Hand.' + side, 'uniform_scale': e['uniform_scale_world'],
              'rel_matrix_bone_local_4x4_row_major': np.round(rn, 6).tolist(),
              'position_m_in_bone_axes': np.round(rn[:3, 3], 5).tolist(), 'rotation_quat_xyzw': np.round(q, 6).tolist(),
              'scale_check': np.round(sc, 6).tolist(), 'source': 'v11/socket_offsets.json ' + k}
json.dump({'note': __doc__, 'bone_space': 'Character1CoatA190.glb Hand.L / Hand.R rest axes (same rest ROTATION as Character1Fresh Hand.L/R); model scale in game = 1.90/1.9016 = 0.99916, hand-bone world scale 0.9992',
           'sockets': res}, open(out, 'w'), indent=1)
print(json.dumps({k: (v['position_m_in_bone_axes'], v['scale_check']) for k, v in res.items()}))
