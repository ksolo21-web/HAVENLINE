#!/usr/bin/env python3
"""Actual full-mesh textured builder views of the v06 axilla strain witness."""
from pathlib import Path
import hashlib
import json
import os
import sys
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'pipeline_tools/deps'))
from render_glb import GLB, render, sheet


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    output = ROOT / 'evidence/rig_v06/axilla_builder_context'
    if output.exists():
        raise FileExistsError(output)
    output.mkdir(parents=True)
    os.environ['RIG_CRITIC_RASTER_LIBRARY'] = str(ROOT / 'pipeline_tools/source_identity_raster.so')
    candidates = [('v05 rejected baseline', 'character1-slender-rig-v05.glb',
                   '52898b634f51a273c98962fef30e7dfc6099b4b64e40ce1ab7eb697cd67bc838'),
                  ('v06 unapproved body trial', 'character1-slender-body-trial-v06.glb',
                   'c7b0a9d3aeeb397cbc3ca3cc259523a9e762bde6a59491da4b75e71fcea910a8')]
    time_s = .7250000238418579
    edge = np.array([20524, 21091])
    frozen = []
    for label, filename, expected in candidates:
        path = ROOT / 'local_rig' / filename
        assert sha(path) == expected
        model = GLB(path)
        animation = next(i for i, a in enumerate(model.j['animations']) if a['name'] == 'Walk')
        positions, normals = model.pose(animation, time_s)
        frozen.append((label, path, expected, model, positions, normals))
    center = frozen[1][4][edge].mean(0)
    files, records = [], []
    for label, path, expected, model, positions, normals in frozen:
        class FixedPose:
            def __getattr__(self, name):
                return getattr(model, name)
            def pose(self, *args, **kwargs):
                return positions, normals
        for title, angle, elevation in [('front', 0, -18), ('left', 90, -18), ('rear', 180, -18)]:
            image = output / (path.stem + '_' + title + '.png')
            render(FixedPose(), image, angle=angle, elevation=elevation, center=center,
                   span=.18, size=(720, 780), caption=f'{label} | Walk .725 | {title}')
            files.append(image)
        rest_length = float(np.linalg.norm(model.pos[edge[0]].astype(float) - model.pos[edge[1]].astype(float)))
        posed_length = float(np.linalg.norm(positions[edge[0]] - positions[edge[1]]))
        records.append({'label': label, 'candidate_sha256': expected, 'edge': edge.tolist(),
                        'rest_length_m': rest_length, 'posed_length_m': posed_length,
                        'ratio': posed_length / rest_length, 'source_positions': model.pos[edge].tolist(),
                        'posed_positions': positions[edge].tolist()})
        assert sha(path) == expected
    sheet(files, output / 'v05-v06-axilla-six-views.jpg', columns=3, thumb=(540, 585))
    report = {'scope': 'Builder full-mesh visual context only, not independent character approval',
              'clip': 'Walk', 'time_s': time_s, 'fixed_world_center': center.tolist(),
              'camera_span_m': .18, 'geometry_hidden_or_removed': False, 'candidates': records,
              'files': {p.name: sha(p) for p in files}, 'script_sha256': sha(Path(__file__))}
    (output / 'manifest.json').write_text(json.dumps(report, indent=2) + '\n')
    print(json.dumps({'sheet': str(output / 'v05-v06-axilla-six-views.jpg')}))


if __name__ == '__main__':
    main()
