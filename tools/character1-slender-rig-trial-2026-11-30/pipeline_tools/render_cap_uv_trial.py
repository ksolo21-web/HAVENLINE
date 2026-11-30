#!/usr/bin/env python3
"""Actual serialized before/after hand views for a bounded UV-only trial."""
from pathlib import Path
import argparse
import hashlib
import json
import os
import sys
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'pipeline_tools/deps'))
from render_glb import GLB, render, sheet


def sha(p):
    return hashlib.sha256(Path(p).read_bytes()).hexdigest()


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('trial', type=Path)
    ap.add_argument('--expected-sha256', required=True)
    ap.add_argument('--out', required=True, type=Path)
    args = ap.parse_args()
    if sha(args.trial) != args.expected_sha256:
        raise ValueError('Trial hash changed')
    args.out.mkdir(parents=True, exist_ok=False)
    os.environ['RIG_CRITIC_RASTER_LIBRARY'] = str(ROOT / 'pipeline_tools/source_identity_raster.so')
    old = GLB(ROOT / 'local_rig/character1-slender-rig-v07.glb')
    new = GLB(args.trial)
    assert np.array_equal(old.tex, new.tex)
    new.tex = old.tex
    mask_path = ROOT / 'evidence/rig_v05/functional_thumb_opposition/integration_hand_mcp_v03/hand_weights_overlay.npz'
    with np.load(mask_path, allow_pickle=False) as z:
        mask = z['accessor_row_mask']
    ai = {a['name']: i for i, a in enumerate(old.j['animations'])}
    views = []
    for clip, t, label in [('FingerProbe', 7.1, 'combined_curl'), ('HandRanges', 2.7, 'fist'), ('HandRanges', 5.75, 'index_pinch')]:
        files = []
        for side, sg in [('L', 1), ('R', -1)]:
            ids = np.flatnonzero(mask & (old.pos[:, 0] * sg > 0))
            p, n = old.pose(ai[clip], t)
            q, m = new.pose(ai[clip], t)
            assert np.array_equal(p, q) and np.array_equal(n, m)
            center = (p[ids].min(0) + p[ids].max(0)) / 2
            for title, el in [('palm', -80), ('back', 80), ('edge', 0)]:
                for tag, model in [('before', old), ('uv_chart', new)]:
                    path = args.out / f'{label}_{side}_{title}_{tag}.png'
                    render(model, path, angle=0, elevation=el, animation=ai[clip], time=t, size=(660, 660), center=center, span=.30, caption=f'{label} {side} {title} | {tag}')
                    views.append({'file': path.name, 'clip': clip, 'seconds': t, 'side': side, 'view': title, 'variant': tag, 'center_gltf': center.tolist(), 'vertical_span_m': .30, 'angle': 0, 'elevation': el, 'size': [660, 660], 'sha256': sha(path)})
                    files.append(path)
        sheet(files, args.out / f'{label}_before_after.jpg', columns=6, thumb=(440, 440))
    manifest = {'status': 'UV_COMPONENT_VIEWS_NOT_QUALITY_APPROVAL', 'before_sha256': sha(old.path), 'trial_sha256': sha(new.path), 'views': views, 'capturer_sha256': sha(__file__), 'renderer_sha256': sha(ROOT / 'pipeline_tools/deps/render_glb.py'), 'hand_mask_sha256': sha(mask_path), 'exact_posed_positions_and_normals_before_after': True}
    (args.out / 'manifest.json').write_text(json.dumps(manifest, indent=2) + '\n')
    print(json.dumps({'views': len(views), 'sheets': 3, 'out': str(args.out)}))


if __name__ == '__main__':
    main()
