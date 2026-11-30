#!/usr/bin/env python3
"""Read-only exact-position cap/outer normal discontinuity observations."""
import os
for _key in ('OMP_NUM_THREADS','OPENBLAS_NUM_THREADS','MKL_NUM_THREADS'):
    os.environ[_key] = '1'
import argparse
import hashlib
import json
from pathlib import Path
import sys
import numpy as np
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE / 'deps'))
from verify_cap_uv_component import parse
from render_glb import GLB


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


class DataGLB(GLB):
    """Same evaluator, skip decoding large textures for a normal-only query."""
    def __init__(self, path):
        self.path = Path(path)
        self.j, self.bin = parse(path)
        self.cache = {}
        self.meshnode = next(i for i,n in enumerate(self.j['nodes']) if 'mesh' in n)
        self.primitive = self.j['meshes'][self.j['nodes'][self.meshnode]['mesh']]['primitives'][0]
        attrs = self.primitive['attributes']
        self.pos, self.norm, self.uv = [self.acc(attrs[k]) for k in ('POSITION','NORMAL','TEXCOORD_0')]
        self.faces = self.acc(self.primitive['indices']).reshape(-1,3)
        self.skin = self.j['skins'][0]
        self.joints, self.weights = self.acc(attrs['JOINTS_0']).astype(int), self.acc(attrs['WEIGHTS_0'])
        self.ibm = self.acc(self.skin['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)


def distribution(values):
    return {'count':len(values), 'minimum_degrees':float(values.min()),
            'median_degrees':float(np.median(values)), 'p95_degrees':float(np.percentile(values,95)),
            'maximum_degrees':float(values.max()), 'over_30_degrees':int((values>30).sum()),
            'over_60_degrees':int((values>60).sum()), 'over_90_degrees':int((values>90).sum())}


def main(args):
    root = HERE.parent
    patch_path = root / 'local_rig/hand_repair_append_arrays_v02.npz'
    slot_path = args.glb.parent / 'report.json'
    inputs = {str(p.resolve()):sha(p) for p in (args.glb, patch_path, slot_path, Path(__file__), HERE/'deps/render_glb.py')}
    model = DataGLB(args.glb)
    patch = np.load(patch_path)
    caps = np.unique(patch['new_faces'][patch['new_face_is_inner_wall']])
    capmask = np.zeros(len(model.pos), bool); capmask[caps] = True
    referenced = np.zeros(len(model.pos), bool); referenced[model.faces.reshape(-1)] = True
    _, inverse = np.unique(model.pos, axis=0, return_inverse=True)
    boundary = []
    for group in np.unique(inverse[caps]):
        members = np.flatnonzero((inverse == group) & referenced)
        inner, outer = members[capmask[members]], members[~capmask[members]]
        boundary.extend((int(a),int(b)) for a in inner for b in outer)
    pairs = np.asarray(boundary, dtype=int)
    assert len(pairs) and np.array_equal(model.pos[pairs[:,0]], model.pos[pairs[:,1]])
    slot_ids = {}
    for slot in json.loads(slot_path.read_text())['slots']:
        for row in slot['rows']:
            assert row not in slot_ids
            slot_ids[row] = slot['slot']
    assert set(slot_ids) == set(caps.tolist())
    clip = next(i for i,a in enumerate(model.j['animations']) if a['name'] == 'FingerProbe')
    posed_p, posed_n = model.pose(clip, 7.1)
    rest_n = model.norm.astype(float)
    rest_n /= np.linalg.norm(rest_n,axis=1,keepdims=True)
    angles = {}
    for label, normals in [('rest',rest_n),('FingerProbe_7_1',posed_n)]:
        dots = np.sum(normals[pairs[:,0]] * normals[pairs[:,1]],axis=1)
        angles[label] = np.degrees(np.arccos(np.clip(dots,-1,1)))
    labels = np.asarray([slot_ids[int(a)] for a,b in pairs])
    slots = {name:{label:distribution(values[labels==name]) for label,values in angles.items()} for name in sorted(set(labels))}
    ranked = np.argsort(angles['rest'])[::-1][:24]
    records = [{'cap_row':int(pairs[i,0]),'coincident_outer_row':int(pairs[i,1]),
                'slot':labels[i], 'rest_position_m':model.pos[pairs[i,0]].tolist(),
                'rest_angle_degrees':float(angles['rest'][i]),
                'posed_angle_degrees':float(angles['FingerProbe_7_1'][i]),
                'rest_cap_normal':rest_n[pairs[i,0]].tolist(), 'rest_outer_normal':rest_n[pairs[i,1]].tolist()}
               for i in ranked]
    assert all(sha(p) == h for p,h in inputs.items())
    report = {'status':'NORMAL_DISCONTINUITY_OBSERVATIONS_NOT_CAUSE_OR_QUALITY_APPROVAL',
        'candidate_sha256':sha(args.glb), 'input_sha256':inputs,
        'cap_rows':len(caps), 'cap_rows_with_exact_outer_coincidence':int(len(np.unique(pairs[:,0]))),
        'exact_position_boundary_pairs':len(pairs), 'rest_positions_exact_at_pairs':True,
        'posed_coincident_position_max_separation_m':float(np.linalg.norm(posed_p[pairs[:,0]]-posed_p[pairs[:,1]],axis=1).max()),
        'global_distributions':{label:distribution(values) for label,values in angles.items()},
        'slot_distributions':slots, 'largest_rest_angle_witnesses':records,
        'limits':['Every compared pair occupies exactly the same original position. No proximity matching is used.',
                  'These are stored vertex normals and their imported CPU skin evaluation, not tangent-space texture normals.',
                  'A large boundary angle demonstrates a shading discontinuity; it does not alone prove the visible defect cause or authorize a normal edit.',
                  'The paired native normal-map control must be visually assessed separately.'],
        'inputs_unchanged':True, 'quality_approval':'NOT_PROVIDED'}
    args.out.parent.mkdir(parents=True, exist_ok=True)
    if args.out.exists(): raise FileExistsError(args.out)
    args.out.write_text(json.dumps(report,indent=2)+'\n')
    print(json.dumps({k:report[k] for k in ['candidate_sha256','cap_rows_with_exact_outer_coincidence','exact_position_boundary_pairs','posed_coincident_position_max_separation_m','global_distributions']},indent=2))


if __name__ == '__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('glb',type=Path);p.add_argument('--out',type=Path,required=True)
    main(p.parse_args())
