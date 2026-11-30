#!/usr/bin/env python3
"""Independent raw-byte proof of the bounded added-cap normal diagnostic."""
import argparse
import copy
import hashlib
import json
from pathlib import Path

import numpy as np
from verify_cap_uv_component import parse, accessor


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def main(args):
    root = Path(__file__).resolve().parents[1]
    patch_path = root/'local_rig/hand_repair_append_arrays_v02.npz'
    inputs = {str(p.resolve()):sha(p) for p in [args.before,args.trial,patch_path,Path(__file__)]}
    old, oldbin = parse(args.before); new,newbin = parse(args.trial)
    assert len(new['accessors']) == len(old['accessors'])+1
    assert len(new['bufferViews']) == len(old['bufferViews'])+1
    assert new['accessors'][:-1] == old['accessors']
    assert new['bufferViews'][:-1] == old['bufferViews']
    assert newbin[:len(oldbin)] == oldbin
    before_primitive = old['meshes'][0]['primitives'][0]
    after_primitive = new['meshes'][0]['primitives'][0]
    assert after_primitive['attributes']['NORMAL'] == len(old['accessors'])
    undone = copy.deepcopy(new)
    undone['accessors'].pop();undone['bufferViews'].pop()
    undone['buffers'] = copy.deepcopy(old['buffers'])
    undone['meshes'][0]['primitives'][0]['attributes']['NORMAL'] = before_primitive['attributes']['NORMAL']
    assert set(new['extras'])-set(old['extras']) == {'boundedCapNormalTrial'}
    undone['extras'].pop('boundedCapNormalTrial')
    assert undone == old
    p = accessor(old,oldbin,before_primitive['attributes']['POSITION'])
    faces = accessor(old,oldbin,before_primitive['indices']).reshape(-1,3)
    a = accessor(old,oldbin,before_primitive['attributes']['NORMAL'])
    b = accessor(new,newbin,after_primitive['attributes']['NORMAL'])
    changed = np.flatnonzero(np.any(a!=b,axis=1))
    patch = np.load(patch_path,allow_pickle=False)
    original_rows = len(p)-len(patch['new_positions'])
    cap_faces = patch['new_faces'][patch['new_face_is_inner_wall']]
    cap_rows = np.unique(cap_faces)
    assert original_rows == 100351 and len(cap_faces)==1271 and len(cap_rows)==1390
    assert len(changed)==1389 and np.isin(changed,cap_rows).all()
    assert (changed>=original_rows).all()
    assert np.isfinite(b).all()
    tri = p[cap_faces].astype(float)
    geometric = np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0])
    geometric /= np.linalg.norm(geometric,axis=1,keepdims=True)
    dots = np.einsum('fki,fi->fk',b[cap_faces].astype(float),geometric)
    assert dots.min()>0
    assert np.max(np.abs(np.linalg.norm(b.astype(float),axis=1)-1))<1e-3
    cap_face_mask = np.zeros(len(faces),bool)
    cap_face_mask[-len(patch['new_faces']):] = patch['new_face_is_inner_wall']
    assert not np.isin(faces[~cap_face_mask],changed).any()
    assert all(sha(path)==digest for path,digest in inputs.items())
    result = {'status':'BOUNDED_CAP_NORMAL_ATTRIBUTE_INTEGRITY_PASS_NOT_APPEARANCE_APPROVAL',
        'before_sha256':sha(args.before),'candidate_sha256':sha(args.trial),'input_sha256':inputs,
        'entire_input_binary_prefix_exact':True,'positions_faces_uv_skin_hierarchy_all_clip_values_images_materials_exact':True,
        'all_original_and_noncap_normal_rows_exact':True,
        'changed_normal_rows':changed.tolist(),'changed_normal_row_count':len(changed),
        'changed_rows_confined_to_authored_cap_only':True,'cap_triangle_count':len(cap_faces),
        'outward_rest_face_corner_dot_minimum':float(dots.min()),
        'maximum_changed_unit_normal_length_error':float(np.max(np.abs(np.linalg.norm(b[changed].astype(float),axis=1)-1))),
        'surface_collision_transfer':'Positions, faces, skin, hierarchy and all clip data remain byte-exact. Numerical position-based surface observations transfer at arbitrary times; normal/shading observations require this candidate.',
        'inputs_unchanged':True,'quality_approval':'NOT_PROVIDED'}
    if args.out.exists():raise FileExistsError(args.out)
    args.out.parent.mkdir(parents=True,exist_ok=True)
    args.out.write_text(json.dumps(result,indent=2)+'\n')
    print(json.dumps({k:v for k,v in result.items() if k not in ['changed_normal_rows','input_sha256']},indent=2))


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('before',type=Path);parser.add_argument('trial',type=Path)
    parser.add_argument('--out',type=Path,required=True)
    main(parser.parse_args())
