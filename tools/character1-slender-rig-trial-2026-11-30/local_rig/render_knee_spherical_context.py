#!/usr/bin/env python3
"""Full-mesh textured comparison of the two frozen deep-knee peak controls."""
from pathlib import Path
import json
import os
import sys
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'pipeline_tools'))
import final_candidate_scan as scan
from render_glb import render, sheet


def main():
    evidence = ROOT / 'evidence/rig_v06/knee_spherical_control/v01'
    report = scan.read_json(evidence / 'report.json')
    output = evidence / 'textured_context'
    if output.exists():
        raise FileExistsError(output)
    output.mkdir()
    candidate = ROOT / 'local_rig/character1-slender-body-trial-v06.glb'
    assert scan.digest(candidate) == report['candidate_sha256']
    model = scan.GLB(candidate)
    animation = next(i for i, a in enumerate(model.j['animations']) if a['name'] == 'DeepKneeProbe')
    os.environ['RIG_CRITIC_RASTER_LIBRARY'] = str(ROOT / 'pipeline_tools/source_identity_raster.so')
    manifests = []
    for ordinal, side, pair in [(2, 'left', (116024, 129478)), (5, 'right', (122459, 139566))]:
        pose_info = report['poses'][ordinal]
        time_s = pose_info['time_s']
        surface = evidence / f'pose_{ordinal:02d}' / 'virtual_surface.npz'
        assert scan.digest(surface) == pose_info['virtual_surface_sha256']
        data = np.load(surface, allow_pickle=False)
        baseline = model.pose(animation, time_s)
        center = baseline[0][model.faces[list(pair)]].reshape(-1, 3).mean(0)
        angles = [(side + ' side', 90 if side == 'left' else 270, 0),
                  ('rear', 180, 0), ('rear low', 135 if side == 'left' else 225, -25)]
        files = []
        for label, points, normals in [('v06 baseline', *baseline),
                                       ('virtual spherical', data['positions'], data['normals'])]:
            class Fixed:
                def __getattr__(self, key):
                    return getattr(model, key)
                def pose(self, *args, **kwargs):
                    return points, normals
            for title, angle, elevation in angles:
                image = output / f'{side}_{label.replace(" ", "-")}_{title.replace(" ", "-")}.png'
                render(Fixed(), image, angle=angle, elevation=elevation,
                       center=center, span=.45, size=(780, 850),
                       caption=f'{label} | {side} 115deg | {title}')
                files.append(image)
        combined = output / f'{side}-peak-six-views.jpg'
        sheet(files, combined, columns=3, thumb=(520, 567))
        manifests.append({'side': side, 'time_s': time_s, 'source_virtual_surface_sha256': scan.digest(surface),
                          'world_camera_center_m': center.tolist(), 'span_m': .45,
                          'all_geometry_retained': True, 'files': {p.name: scan.digest(p) for p in files},
                          'sheet': combined.name, 'sheet_sha256': scan.digest(combined)})
    assert scan.digest(candidate) == report['candidate_sha256']
    scan.atomic_json(output / 'manifest.json', {'candidate_sha256': report['candidate_sha256'],
                     'script_sha256': scan.digest(__file__), 'views': manifests,
                     'scope': 'Builder comparison of a numerical causal control, not quality approval'})
    print(json.dumps({'output': str(output), 'actual_views': 12}))


if __name__ == '__main__':
    main()
