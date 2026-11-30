#!/usr/bin/env python3
"""Independent read-only UV-only delta proof; no image decoding or quality inference."""
import argparse
import copy
import hashlib
import json
from pathlib import Path
import struct
import numpy as np
from PIL import Image


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def parse(path):
    data = Path(path).read_bytes()
    assert struct.unpack_from('<III', data) == (0x46546c67, 2, len(data))
    chunks = {}
    offset = 12
    while offset < len(data):
        length, kind = struct.unpack_from('<II', data, offset)
        assert kind not in chunks
        chunks[kind] = data[offset + 8:offset + 8 + length]
        offset += 8 + length
    assert offset == len(data) and set(chunks) == {0x4e4f534a, 0x004e4942}
    return json.loads(chunks[0x4e4f534a]), chunks[0x004e4942]


def accessor(doc, binary, index):
    item = doc['accessors'][index]
    assert 'sparse' not in item and not item.get('normalized')
    view = doc['bufferViews'][item['bufferView']]
    dtype = np.dtype({5126:'<f4', 5125:'<u4', 5123:'<u2', 5121:'u1'}[item['componentType']])
    count = {'SCALAR':1, 'VEC2':2, 'VEC3':3, 'VEC4':4, 'MAT4':16}[item['type']]
    start = view.get('byteOffset', 0) + item.get('byteOffset', 0)
    return np.ndarray((item['count'], count), dtype=dtype, buffer=binary, offset=start,
                      strides=(view.get('byteStride', count * dtype.itemsize), dtype.itemsize)).copy()


def main(args):
    root = Path(__file__).resolve().parents[1]
    folder = args.trial.parent
    report_path, view_manifest_path = folder / 'report.json', folder / 'views/manifest.json'
    patch_path = root / 'local_rig/hand_repair_append_arrays_v02.npz'
    inputs = {str(p.resolve()): sha(p) for p in (args.before, args.trial, patch_path, report_path, view_manifest_path, Path(__file__))}
    supplied = json.loads(report_path.read_text())
    assert supplied['input']['sha256'] == sha(args.before)
    assert supplied['output']['sha256'] == sha(args.trial)
    before, oldbin = parse(args.before)
    after, newbin = parse(args.trial)
    oldprim, newprim = before['meshes'][0]['primitives'][0], after['meshes'][0]['primitives'][0]
    assert len(after['accessors']) == len(before['accessors']) + 1
    assert len(after['bufferViews']) == len(before['bufferViews']) + 1
    assert after['accessors'][:-1] == before['accessors']
    assert after['bufferViews'][:-1] == before['bufferViews']
    assert newbin[:len(oldbin)] == oldbin
    assert newprim['attributes']['TEXCOORD_0'] == len(before['accessors'])
    restored = copy.deepcopy(after)
    restored['accessors'].pop()
    restored['bufferViews'].pop()
    restored['buffers'] = copy.deepcopy(before['buffers'])
    restored['meshes'][0]['primitives'][0]['attributes']['TEXCOORD_0'] = oldprim['attributes']['TEXCOORD_0']
    assert set(after.get('extras', {})) - set(before.get('extras', {})) == {'boundedCapUvTrial'}
    assert all(after['extras'][k] == v for k,v in before.get('extras', {}).items())
    restored['extras'].pop('boundedCapUvTrial')
    assert restored == before, 'An unpermitted scene, skin, motion, material or accessor definition changed'
    olduv = accessor(before, oldbin, oldprim['attributes']['TEXCOORD_0'])
    newuv = accessor(after, newbin, newprim['attributes']['TEXCOORD_0'])
    assert olduv.dtype == newuv.dtype == np.dtype('<f4') and olduv.shape == newuv.shape
    assert np.isfinite(newuv).all()
    changed = np.flatnonzero(np.any(olduv != newuv, axis=1))
    patch = np.load(patch_path, allow_pickle=False)
    original_count = len(olduv) - len(patch['new_positions'])
    capfaces = patch['new_faces'][patch['new_face_is_inner_wall']]
    caprows = np.unique(capfaces)
    assert np.array_equal(changed, caprows)
    assert np.array_equal(changed, np.asarray(supplied['changed_uv_rows']))
    assert (changed >= original_count).all()
    assert (patch['new_vertex_source_face_ids'][changed - original_count] == -1).all()
    assert np.array_equal(newuv[:original_count], olduv[:original_count])
    faces = accessor(after, newbin, newprim['indices']).reshape(-1, 3)
    assert np.array_equal(faces[-len(patch['new_faces']):], patch['new_faces'])
    capmask = np.zeros(len(faces), bool)
    capmask[-len(patch['new_faces']):] = patch['new_face_is_inner_wall']
    assert np.array_equal(np.isin(faces, changed).any(axis=1), capmask), 'UV change escaped authored cap faces'
    uvtri = newuv[capfaces].astype(float)
    p, q = uvtri[:, 1] - uvtri[:, 0], uvtri[:, 2] - uvtri[:, 0]
    area = np.abs(p[:, 0] * q[:, 1] - p[:, 1] * q[:, 0]) / 2
    assert (area > 0).all()
    view_manifest = json.loads(view_manifest_path.read_text())
    assert view_manifest['before_sha256'] == sha(args.before) and view_manifest['trial_sha256'] == sha(args.trial)
    pairs = {}
    for view in view_manifest['views']:
        # v01 records paths relative to the trial, v02 relative to its views
        # manifest. Accept the unique existing documented relative location.
        candidates = {p.resolve() for p in (folder / view['file'], view_manifest_path.parent / view['file']) if p.is_file()}
        assert len(candidates) == 1, 'Missing or ambiguous capture path'
        file = next(iter(candidates))
        assert sha(file) == view['sha256']
        key = (view['clip'], view['seconds'], view['side'], view['view'])
        pairs.setdefault(key, {})[view['variant']] = file
    assert len(view_manifest['views']) == 36 and len(pairs) == 18
    image_rows = []
    for key, pair in pairs.items():
        a = np.asarray(Image.open(pair['before']).convert('RGB'))[50:]
        b = np.asarray(Image.open(pair['uv_chart']).convert('RGB'))[50:]
        assert a.shape == b.shape
        changed_pixels = np.any(a != b, axis=2)
        delta = b.astype(float) - a.astype(float)
        luma = delta @ np.array([.2126, .7152, .0722])
        image_rows.append({'clip':key[0], 'time_s':key[1], 'side':key[2], 'view':key[3],
            'changed_model_pixels':int(changed_pixels.sum()),
            'mean_stored_RGB_luma_change_on_changed_pixels':float(luma[changed_pixels].mean()) if changed_pixels.any() else 0,
            'interpretation':'Header excluded; stored RGB-luma difference is an appearance observation, not physical radiance or a score.'})
    assert all(sha(path) == digest for path,digest in inputs.items())
    result = {'status':'BOUNDED_UV_ATTRIBUTE_INTEGRITY_PASS_NOT_APPEARANCE_APPROVAL',
        'candidate_sha256':sha(args.trial), 'baseline_sha256':sha(args.before), 'input_sha256':inputs,
        'entire_original_binary_prefix_exact':True,
        'all_scene_skin_animation_and_material_definitions_exact_except_new_uv_accessor_and_provenance':True,
        'all_original_source_uv_rows_exact':True, 'all_noncap_uv_rows_exact':True,
        'positions_normals_faces_weights_joints_inverse_binds_and_every_clip_value_exact':True,
        'all_images_samplers_and_materials_exact':True,
        'changed_uv_rows':changed.tolist(), 'changed_uv_row_count':len(changed),
        'cap_triangle_count':len(capfaces), 'original_accessor_row_count':original_count,
        'changed_rows_exactly_authored_cap_rows_with_no_surface_interpolation_claim':True,
        'old_cap_unique_uvs':len(np.unique(olduv[caprows], axis=0)),
        'new_cap_unique_uvs':len(np.unique(newuv[caprows], axis=0)),
        'minimum_cap_uv_triangle_area':float(area.min()), 'zero_area_cap_uv_triangles':int((area == 0).sum()),
        'view_hashes_verified':len(view_manifest['views']), 'image_comparisons':image_rows,
        'numeric_surface_transfer':'Every pose, including arbitrary times evaluated with the same interpolation, is numerically identical to the baseline because its original complete skin/geometry/clip data and scene graph remain exact. No numeric scan results are fabricated or marked completed by this proof.',
        'limits':['Only the independent attribute-delta mechanics are passed here.',
                  'Textured appearance, temporal appearance and native PBR require actual visual review.',
                  'No approval of the underlying repaired hand geometry, weights, motion, complete hands or character is supplied.'],
        'inputs_unchanged':True, 'quality_approval':'NOT_PROVIDED'}
    args.out.parent.mkdir(parents=True, exist_ok=True)
    if args.out.exists():
        raise FileExistsError(args.out)
    args.out.write_text(json.dumps(result, indent=2) + '\n')
    print(json.dumps({k:v for k,v in result.items() if k not in {'changed_uv_rows','input_sha256','image_comparisons'}}, indent=2))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('before', type=Path)
    parser.add_argument('trial', type=Path)
    parser.add_argument('--out', type=Path, required=True)
    main(parser.parse_args())
