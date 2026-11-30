#!/usr/bin/env python3
"""Preserve only the completed hash/area observations on rejected cap v01.

No collision, topology, native normal or appearance audit is performed here.
The parent stopped further clearance work after the actual native controls
failed. The original diagnostic remains immutable and unselected.
"""
import argparse
import hashlib
import json
from pathlib import Path
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
EXPECTED = {
    'coarse_baseline.npz': '5e6b31a21a4a86a6ebdeffdca9e1915d9cf95c86272542d83763da0a47b4d000',
    'rest_refined_zero_bevel.npz': '3adffc57ad2eff873d848710279b78bbad744e21a2003bc3bed8b4b41c90e981',
    'rest_refined_round_0p75mm.npz': 'bcc5b66dae9d7b35bb24310f4e7dac036f71da093d517e2467680039a9c0d8db',
}


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def main(args):
    folder = args.folder.resolve(); out = args.out.resolve()
    if out.exists():
        raise FileExistsError(out)
    cases = []
    for name, expected in EXPECTED.items():
        path = folder / name
        assert sha(path) == expected
        with np.load(path, allow_pickle=False) as archive:
            p, faces, cap = archive['positions'], archive['faces'], archive['cap_face_mask']
            tri = p[faces]
            area2 = np.linalg.norm(np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]), axis=1)
            cases.append({'path': str(path.relative_to(ROOT)), 'sha256': expected,
                'rows': len(p), 'faces': len(faces), 'cap_faces': int(cap.sum()),
                'nonfinite_position_values': int((~np.isfinite(p)).sum()),
                'exact_zero_double_area_faces': int((area2 == 0).sum()),
                'below_existing_collision_core_double_area_cutoff_1e_minus14': np.flatnonzero(area2 <= 1e-14).tolist(),
                'minimum_cap_double_area_m2': float(area2[cap].min()),
                'smallest_five_cap_faces': np.flatnonzero(cap)[np.argsort(area2[cap])[:5]].tolist()})
        assert sha(path) == expected
    result = {'status': 'PARTIAL_HASH_AND_FLOAT64_AREA_OBSERVATIONS_ONLY',
        'clip': 'FingerProbe', 'time_s': 7.1, 'cases': cases,
        'clearance': 'UNTESTED_NO_SCAN_LAUNCHED', 'independent_topology': 'UNTESTED',
        'native_normals': 'NOT_EVALUATED_BY_THIS_TOOL',
        'reason_work_stopped': 'Parent stopped clearance work after the actual native v01 appearance controls failed; the diagnostic remains unselected.',
        'inputs_unchanged': True, 'tool_sha256': sha(__file__),
        'limits': ['These are float64 saved-array triangle areas, not Blender imported corner normals.',
                   'A nonzero but very small facet falls below the unchanged collision-core cutoff; this observation does not classify its contacts.',
                   'No causation is inferred between small facets and native zero normals.',
                   'No rest-rig export, functional animation or character quality approval.'],
        'quality_approval': 'NOT_PROVIDED'}
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(result, indent=2, allow_nan=False) + '\n')
    print(json.dumps({'report': str(out), 'sha256': sha(out), 'cases': cases}, indent=2))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--folder', type=Path, required=True)
    parser.add_argument('--out', type=Path, required=True)
    main(parser.parse_args())
