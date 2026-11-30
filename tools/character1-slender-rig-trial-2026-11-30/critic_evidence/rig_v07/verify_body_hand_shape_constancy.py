"""Read-only structural and actual-pose bound for hand shapes in the body clips."""
from pathlib import Path
import hashlib
import json
import sys
import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / 'pipeline_tools/deps'))
from render_glb import GLB

SRC = ROOT / 'local_rig/character1-slender-rig-v07.glb'
SHA = '7b3f2a76b1a203133c0ef8a2d7bc978851c294c363c5781c4f6b5a6a3c72a61f'
digest = lambda p: hashlib.sha256(Path(p).read_bytes()).hexdigest()
assert digest(SRC) == SHA
m = GLB(SRC)
overlay = ROOT / 'evidence/rig_v05/functional_thumb_opposition/integration_hand_mcp_v03/hand_weights_overlay.npz'
mask = np.load(overlay)['accessor_row_mask'].astype(bool)
faces = np.flatnonzero(mask[m.faces].any(1))
all_rows = np.unique(m.faces[faces])
parents = {child: i for i, n in enumerate(m.j['nodes']) for child in n.get('children', [])}
node_names = {n.get('name', str(i)): i for i, n in enumerate(m.j['nodes'])}

def route(node, ancestor):
    path = []
    while node != ancestor:
        path.append(node)
        if node not in parents:
            return None
        node = parents[node]
    return path

sets = {}
for side, sign in [('L', 1), ('R', -1)]:
    rows = all_rows[m.pos[all_rows, 0] * sign > 0]
    joint_slots = np.unique(m.joints[rows][m.weights[rows] > 0])
    nodes = [m.skin['joints'][int(i)] for i in joint_slots]
    forearm = node_names['Forearm.' + side]
    routes = {node: route(node, forearm) for node in nodes}
    assert all(path is not None for path in routes.values()), routes
    below = sorted(set(node for path in routes.values() for node in path))
    sets[side] = {'rows': rows, 'forearm': forearm, 'below': below, 'influence_nodes': nodes}

records = []
actual_shapes = {}
for ai, animation in enumerate(m.j['animations']):
    if animation['name'] not in ['Walk', 'WalkForward', 'Run', 'RunForward', 'DeepKneeProbe']:
        continue
    duration = m.duration(ai)
    relevant_nodes = set(sets['L']['below'] + sets['R']['below'])
    channels = []
    for channel in animation['channels']:
        target = channel['target']
        if target['node'] not in relevant_nodes:
            continue
        sampler = animation['samplers'][channel['sampler']]
        values = m.acc(sampler['output'])
        delta = float(np.max(np.abs(values.astype(np.float64) - values[0])))
        # Preserve the nonzero key residue; do not claim byte-identical constant tracks.
        assert delta <= 1e-12, (animation['name'], target, delta)
        assert sampler.get('interpolation', 'LINEAR') in ['LINEAR', 'STEP']
        channels.append({'node': m.j['nodes'][target['node']]['name'], 'path': target['path'],
                         'key_count': len(values), 'maximum_stored_component_change': delta})
    samples = np.unique(np.r_[np.linspace(0, duration, 9), duration*.31, duration*.73])
    side_records = []
    for side, s in sets.items():
        rows, anchor = s['rows'], s['forearm']
        local0 = None
        homogeneous0 = None
        maximum_local = 0.
        maximum_homogeneous = 0.
        weight_sum = m.weights[rows].astype(np.float64).sum(1)
        for t in samples:
            g = m.globals(ai, float(t))
            mat = g[m.skin['joints']] @ m.ibm
            b = np.einsum('vk,vkij->vij', m.weights[rows], mat[m.joints[rows]])
            p = np.einsum('vij,vj->vi', b[:, :3, :3], m.pos[rows]) + b[:, :3, 3]
            inv = np.linalg.inv(g[anchor])
            local = p @ inv[:3, :3].T + inv[:3, 3]
            hom = p @ inv[:3, :3].T + weight_sum[:, None] * inv[:3, 3]
            if local0 is None:
                local0, homogeneous0 = local, hom
            maximum_local = max(maximum_local, float(np.linalg.norm(local-local0, axis=1).max()))
            maximum_homogeneous = max(maximum_homogeneous, float(np.linalg.norm(hom-homogeneous0, axis=1).max()))
        actual_shapes[(animation['name'], side)] = homogeneous0
        side_records.append({'side': side, 'all_hand_touching_face_rows': len(rows),
             'forearm_ancestor': m.j['nodes'][anchor]['name'],
             'every_positive_influence_is_forearm_or_descendant': True,
             'influence_joint_names': [m.j['nodes'][i]['name'] for i in s['influence_nodes']],
             'maximum_actual_forearm_local_point_variation_m': maximum_local,
             'maximum_weight_sum_aware_homogeneous_variation_m': maximum_homogeneous,
             'maximum_weight_sum_error': float(np.abs(weight_sum-1).max())})
    records.append({'clip': animation['name'], 'duration_s': duration,
                    'descendant_channels_with_measured_key_roundoff': channels,
                    'maximum_stored_descendant_component_variation': max(c['maximum_stored_component_change'] for c in channels),
                    'unkeyed_descendant_trs_remain_constant_node_rest_values': True,
                    'actual_check_times_s': samples.tolist(), 'hands': side_records})

pairing = []
for a,b in [('Walk','WalkForward'),('Run','RunForward')]:
    pairing.append({'clips':[a,b], 'maximum_forearm_local_hand_shape_difference_m':
        max(float(np.linalg.norm(actual_shapes[(a,s)]-actual_shapes[(b,s)],axis=1).max()) for s in ['L','R'])})

report = {
    'status': 'PASS_FIXED_BODY_CLIP_HAND_SHAPE_WITH_RECORDED_MACHINE_ROUNDOFF',
    'candidate': str(SRC.relative_to(ROOT)), 'candidate_sha256': SHA,
    'hand_overlay_sha256': digest(overlay),
    'hand_overlay_rows': int(mask.sum()), 'hand_touching_faces': len(faces),
    'referenced_rows_of_all_hand_touching_faces': len(all_rows),
    'clips': records, 'paired_forward_shape_comparison': pairing,
    'proof': 'Every positive skin influence of every vertex of all hand-touching faces is the corresponding forearm or its descendant. Keyed descendant TRS components have only the explicitly recorded near-zero machine roundoff, with LINEAR/STEP interpolation; unkeyed components are constant node values. Each clip therefore carries a fixed local hand shape to the measured precision. Actual sampled local-point variation includes the explicitly measured tiny float32 weight-sum residual. This is not a claim of bitwise rigidity or exact constant key arrays.',
    'transfer_scope': 'One current-export multiview inspection of each distinct body-clip hand shape can cover its internal deformation appearance. It does not cover movement relative to the torso, sleeve or other hand, which still requires the full current-character collision scan and actual interaction context. Lighting changes with global hand orientation also require appearance review.',
    'appearance_approved': False, 'whole_hand_approved': False, 'whole_rig_approved': False,
    'candidate_unchanged': digest(SRC) == SHA,
}
out = HERE / 'body-clip-hand-shape-constancy.json'
out.write_text(json.dumps(report, indent=2) + '\n')
print(json.dumps({'file':str(out.relative_to(ROOT)), 'sha256':digest(out),
 'hand_touching_faces':len(faces),'rows':len(all_rows),
 'max_stored_descendant_component_variation':max(c['maximum_stored_descendant_component_variation'] for c in records),
 'max_local_point_variation_m':max(h['maximum_actual_forearm_local_point_variation_m'] for c in records for h in c['hands']),
 'paired_forward_shapes':pairing},indent=2))
