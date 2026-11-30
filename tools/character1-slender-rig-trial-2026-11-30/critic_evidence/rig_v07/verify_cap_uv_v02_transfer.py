"""Independent exact physical-evidence transfer gate for the cap UV trial."""
from pathlib import Path
import copy
import hashlib
import json
import struct
import sys
import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / 'pipeline_tools/deps'))
from render_glb import GLB

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def chunks(path):
    raw = path.read_bytes()
    length = struct.unpack_from('<I', raw, 12)[0]
    document = json.loads(raw[20:20 + length])
    offset = 20 + length
    bin_length = struct.unpack_from('<I', raw, offset)[0]
    return document, raw[offset + 8:offset + 8 + bin_length]

before = ROOT / 'local_rig/character1-slender-rig-v07.glb'
after = ROOT / 'evidence/rig_v07/cap_uv_repair/v02/cap-uv-trial.glb'
before_sha = '7b3f2a76b1a203133c0ef8a2d7bc978851c294c363c5781c4f6b5a6a3c72a61f'
after_sha = 'f7816e3e6a611b7ba46518b8d93d74939781ae3147d58767f97dedd3952023a5'
assert sha(before) == before_sha and sha(after) == after_sha
j0, bin0 = chunks(before)
j1, bin1 = chunks(after)
assert bin1[:len(bin0)] == bin0
assert j1['accessors'][:len(j0['accessors'])] == j0['accessors']
assert j1['bufferViews'][:len(j0['bufferViews'])] == j0['bufferViews']
assert len(j1['accessors']) == len(j0['accessors']) + 1
assert len(j1['bufferViews']) == len(j0['bufferViews']) + 1

restored = copy.deepcopy(j1)
restored['accessors'] = restored['accessors'][:len(j0['accessors'])]
restored['bufferViews'] = restored['bufferViews'][:len(j0['bufferViews'])]
restored['buffers'] = j0['buffers']
restored['meshes'][0]['primitives'][0]['attributes']['TEXCOORD_0'] = j0['meshes'][0]['primitives'][0]['attributes']['TEXCOORD_0']
added_extras = sorted(set(j1.get('extras', {})) - set(j0.get('extras', {})))
for k, v in j0.get('extras', {}).items():
    assert j1['extras'][k] == v
for k in added_extras:
    restored['extras'].pop(k)
assert restored == j0

b, a = GLB(before), GLB(after)
parity = {k: bool(np.array_equal(getattr(b, k), getattr(a, k))) for k in ['pos', 'norm', 'faces', 'joints', 'weights', 'ibm']}
assert all(parity.values())
patch = np.load(ROOT / 'local_rig/hand_repair_append_arrays_v02.npz')
original = GLB(ROOT / 'source/01a011c7-d13a-74a3-aff4-45e8890012d9.glb')
retained_count = len(original.faces) - len(patch['removed_face_ids'])
cap_faces = retained_count + np.flatnonzero(patch['new_face_is_inner_wall'])
cap_rows = np.unique(a.faces[cap_faces])
changed_rows = np.flatnonzero(np.any(a.uv != b.uv, axis=1))
assert np.array_equal(changed_rows, cap_rows)
other_rows = np.setdiff1d(np.arange(len(a.pos)), cap_rows)
assert np.array_equal(a.uv[other_rows], b.uv[other_rows])
uv_tri = a.uv[a.faces[cap_faces]].astype(np.float64)
uv_e1 = uv_tri[:, 1] - uv_tri[:, 0]
uv_e2 = uv_tri[:, 2] - uv_tri[:, 0]
uv_area = np.abs(uv_e1[:, 0] * uv_e2[:, 1] - uv_e1[:, 1] * uv_e2[:, 0]) / 2
assert np.isfinite(a.uv).all() and (uv_area > 0).all()

direct_checks = []
for clip, time in [('FingerProbe', 7.1), ('HandRanges', 2.7), ('HandRanges', 5.75)]:
    index = next(i for i, c in enumerate(a.j['animations']) if c['name'] == clip)
    bp, bn = b.pose(index, time)
    ap, an = a.pose(index, time)
    assert np.array_equal(bp, ap) and np.array_equal(bn, an)
    direct_checks.append({'clip': clip, 'time_s': time, 'positions_array_exact': True, 'vertex_normals_array_exact': True})

result = {
    'status': 'PASS_EXACT_PHYSICAL_EVIDENCE_TRANSFER_ONLY',
    'before': {'path': str(before.relative_to(ROOT)), 'sha256': before_sha},
    'after': {'path': str(after.relative_to(ROOT)), 'sha256': after_sha},
    'all_original_binary_bytes_preserved_as_prefix': True,
    'original_binary_prefix_bytes': len(bin0),
    'all_original_accessors_and_buffer_views_preserved': True,
    'all_nodes_skins_animations_materials_image_references_and_other_original_document_fields_exact': True,
    'additional_metadata_keys': added_extras,
    'physical_array_parity': parity,
    'cap_rows_changed': len(changed_rows),
    'cap_triangle_count': len(cap_faces),
    'changed_uv_rows_exactly_equal_independently_reconstructed_cap_rows': True,
    'all_noncap_uv_rows_exact': True,
    'cap_unique_uv_count_before': len(np.unique(b.uv[cap_rows], axis=0)),
    'cap_unique_uv_count_after': len(np.unique(a.uv[cap_rows], axis=0)),
    'minimum_cap_uv_area': float(uv_area.min()),
    'direct_actual_skin_checks': direct_checks,
    'transfer_scope': 'All actual geometry, skin deformation, physical contact/collision, root travel and temporal-motion evidence from v07 transfers unchanged because the entire original binary and all deformation semantics are identical. Only the cap UV reference changes. Stored and skinned vertex normals are exact; shading may change through texture sampling or normal-map tangent construction and requires fresh visual review.',
    'appearance_approved': False,
    'whole_rig_approved': False,
}
p = HERE / 'cap-uv-v02-evidence-transfer.json'
p.write_text(json.dumps(result, indent=2) + '\n')
print(json.dumps({'path': str(p.relative_to(ROOT)), 'sha256': sha(p), 'status': result['status'], 'changed_cap_rows': len(cap_rows)}))
