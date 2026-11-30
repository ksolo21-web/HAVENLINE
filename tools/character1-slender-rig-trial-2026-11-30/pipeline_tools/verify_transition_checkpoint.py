#!/usr/bin/env python3
"""Independent byte-identity audit of the compact transition checkpoint.

Original NPZs are read only. Reconstructed containers live in a new temporary
directory and are removed only after their hashes and ZIP CRCs are verified.
"""
import os
for key in ('OMP_NUM_THREADS', 'OPENBLAS_NUM_THREADS', 'MKL_NUM_THREADS'):
    os.environ[key] = '1'
from pathlib import Path
import argparse
import hashlib
import json
import platform
import sys
import tempfile
import zipfile
import zlib

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'pipeline_tools/deps'))
from render_glb import GLB


def sha(path):
    h = hashlib.sha256()
    with Path(path).open('rb') as f:
        while block := f.read(4 * 1024 * 1024):
            h.update(block)
    return h.hexdigest()


def array_sha(a):
    return hashlib.sha256(np.ascontiguousarray(a).tobytes()).hexdigest()


def descriptor(path):
    p = Path(path).resolve()
    return {'path': str(p.relative_to(ROOT)), 'sha256': sha(p)}


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--manifest', type=Path, required=True)
    ap.add_argument('--out', type=Path, required=True)
    ap.add_argument('--temporary-parent', type=Path, default=Path('/dev/shm'))
    args = ap.parse_args()
    if args.out.exists():
        raise FileExistsError('Preserve frozen verification; choose a new output directory')
    manifest_path = args.manifest.resolve()
    compact_root = manifest_path.parent
    manifest = json.loads(manifest_path.read_text())
    assert manifest['status'] == 'ALL_EIGHT_ORIGINAL_NPZ_FILES_LOSSLESSLY_RECONSTRUCTED'
    model_path = ROOT / manifest['candidate_relative_path']
    assert sha(model_path) == manifest['candidate_sha256']
    model = GLB(model_path)
    implementation = ROOT / 'pipeline_tools/compact_transition_checkpoint.py'
    assert sha(implementation) == manifest['script_sha256']
    mixer = ROOT / 'pipeline_tools/offline_transition_mixer.py'
    assert sha(mixer) == manifest['mixer_sha256']
    raw_manifest = ROOT / 'evidence/rig_v07/transitions/raw/manifest.json'
    ground_manifest = ROOT / 'evidence/rig_v07/transitions/grounded/manifest.json'
    assert sha(raw_manifest) == manifest['raw_manifest_sha256']
    assert sha(ground_manifest) == manifest['grounded_manifest_sha256']
    inputs = [manifest_path, model_path, implementation, mixer, raw_manifest, ground_manifest,
              ROOT / 'pipeline_tools/deps/render_glb.py',
              ROOT / 'pipeline_tools/measure_cap_boundary_normals.py',
              ROOT / 'pipeline_tools/verify_cap_uv_component.py', Path(__file__)]
    inputs += [compact_root / c[m]['compact_relative_path'] for c in manifest['cases'] for m in ('raw', 'grounded')]
    hashes_before = [descriptor(p) for p in inputs]
    args.out.mkdir(parents=True)
    records = []
    array_count = 0
    with tempfile.TemporaryDirectory(prefix='5965ad90f4e4-transition-independent-', dir=args.temporary_parent) as temporary:
        temporary_root = Path(temporary)
        for case in manifest['cases']:
            compact = {}
            for mode in ('raw', 'grounded'):
                spec = case[mode]
                p = compact_root / spec['compact_relative_path']
                assert sha(p) == spec['compact_sha256']
                assert p.stat().st_size == spec['compact_bytes']
                with np.load(p, allow_pickle=False) as z:
                    compact[mode] = {k: z[k] for k in z.files}
                assert set(compact[mode]) == set(spec['array_order']) - {'positions', 'normals'}
            # Independent implementation, not the compactor's DataGLB loader,
            # raw_surface(), ordered(), assert_arrays(), or restore() functions.
            worlds = compact['raw']['global_matrices']
            p = np.empty((len(worlds), len(model.pos), 3), np.float64)
            n = np.empty_like(p)
            for i, world in enumerate(worlds):
                joint_matrices = world[model.skin['joints']] @ model.ibm
                blended = np.einsum('vk,vkij->vij', model.weights, joint_matrices[model.joints])
                p[i] = np.einsum('vij,vj->vi', blended[:, :3, :3], model.pos) + blended[:, :3, 3]
                linear = blended[:, :3, :3]
                gram = np.einsum('nji,njk->nik', joint_matrices[:, :3, :3], joint_matrices[:, :3, :3])
                isotropic = np.trace(gram, axis1=1, axis2=2)[:, None, None] / 3 * np.eye(3)
                if np.max(np.abs(gram - isotropic)) > 1e-5:
                    linear = np.linalg.inv(linear).transpose(0, 2, 1)
                normals = np.einsum('vij,vj->vi', linear, model.norm)
                normals /= np.maximum(np.linalg.norm(normals, axis=1, keepdims=True), 1e-15)
                n[i] = normals
            grounded = p.copy()
            grounded[:, :, 1] += compact['grounded']['ground_lift_y'][:, None]
            for mode, positions in [('raw', p), ('grounded', grounded)]:
                spec = case[mode]
                values = dict(compact[mode], positions=positions, normals=n)
                ordered = {k: values[k] for k in spec['array_order']}
                assert set(ordered) == set(values)
                for k, a in ordered.items():
                    expected = spec['arrays'][k]
                    assert str(a.dtype) == expected['dtype']
                    assert list(a.shape) == expected['shape']
                    assert array_sha(a) == expected['sha256'], (case['directory'], mode, k)
                    array_count += 1
                original = ROOT / spec['original_relative_path']
                assert sha(original) == spec['original_npz_sha256']
                assert original.stat().st_size == spec['original_npz_bytes']
                target = temporary_root / spec['original_relative_path']
                assert target.is_relative_to(temporary_root) and target != original
                target.parent.mkdir(parents=True, exist_ok=True)
                np.savez_compressed(target, **ordered)
                target_hash = sha(target)
                assert target_hash == spec['original_npz_sha256']
                assert target.stat().st_size == original.stat().st_size
                with zipfile.ZipFile(target) as z:
                    assert z.namelist() == [k + '.npy' for k in spec['array_order']]
                    assert z.testzip() is None
                records.append({'case': case['directory'], 'mode': mode,
                                'original_relative_path': spec['original_relative_path'],
                                'original_sha256': spec['original_npz_sha256'],
                                'independently_reconstructed_sha256': target_hash,
                                'bytes': target.stat().st_size, 'array_count': len(ordered),
                                'all_array_dtype_shape_and_hash_checks': True,
                                'original_key_order_exact': True, 'container_byte_identity': True,
                                'reconstructed_zip_crc_valid': True})
                print(json.dumps({'verified_archives': len(records), 'required_archives': 8,
                                  'case': case['directory'], 'mode': mode, 'sha256': target_hash}), flush=True)
            del compact, p, n, grounded, ordered, values
    assert len(records) == 8
    assert sum(r['bytes'] for r in records) == manifest['original_npz_bytes']
    assert hashes_before == [descriptor(p) for p in inputs]
    # Rehash the originals after the complete replay, not just before each case.
    for r in records:
        assert sha(ROOT / r['original_relative_path']) == r['original_sha256']
    report = {'status': 'INDEPENDENT_LOSSLESS_STORAGE_REPLAY_VERIFIED',
              'quality_approval': 'NOT_PROVIDED', 'inputs': hashes_before,
              'method': 'Separate implementation of raw LBS position/normal evaluation using the pinned GLB parser, saved raw globals and original v07. Grounding copies raw positions then adds the saved Y lift. The compactor restore helpers were not called.',
              'original_archives_verified': len(records), 'array_specifications_verified': array_count,
              'original_archive_bytes': sum(r['bytes'] for r in records),
              'compact_archive_bytes': manifest['compact_npz_bytes'], 'archives': records,
              'temporary_restore_tree_removed_after_verification': True,
              'original_files_and_compact_inputs_unchanged': True,
              'python_version': platform.python_version(), 'numpy_version': np.__version__,
              'zlib_runtime_version': zlib.ZLIB_RUNTIME_VERSION,
              'limits': ['This is storage/replay verification only; it does not approve model quality or the offline mixer.',
                         'Container byte identity is proven in the recorded environment. A changed ZIP/compression implementation may preserve all arrays yet change container bytes; such a difference must remain explicit.',
                         'The compact restore implementation additionally imports measure_cap_boundary_normals.py and verify_cap_uv_component.py; their hashes are recorded here for the code checkpoint.']}
    (args.out / 'report.json').write_text(json.dumps(report, indent=2) + '\n')
    print(json.dumps({'stage': 'complete', 'report': descriptor(args.out / 'report.json'),
                      'archives': len(records), 'array_specifications': array_count}), flush=True)


if __name__ == '__main__':
    main()
