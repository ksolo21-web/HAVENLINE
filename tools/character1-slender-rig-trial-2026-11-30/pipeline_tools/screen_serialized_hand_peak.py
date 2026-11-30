#!/usr/bin/env python3
"""Capture and screen one actual serialized GLB hand pose without editing it.

All stored animation channels, including helper tracks, are evaluated by the
pinned GLB renderer. The collision query is the complete affected hand surface
against the entire character, with every event retained. No quality score is
inferred from event counts or intersection-segment length.
"""
from pathlib import Path
from types import SimpleNamespace
import argparse
import gzip
import hashlib
import json
import os
import sys
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT / 'pipeline_tools/deps'), str(ROOT / 'pipeline_tools'), str(ROOT / 'local_rig')]
import render_glb as renderer
import triangle_collision as collision
from review_mcp_web_component import finite_pair


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def rel(path):
    return str(Path(path).resolve().relative_to(ROOT))


def basis(angle, elevation):
    az, el = np.deg2rad([angle, elevation])
    forward = np.array([np.sin(az) * np.cos(el), np.sin(el), np.cos(az) * np.cos(el)])
    right = np.cross([0., 1., 0.], forward)
    right /= np.linalg.norm(right)
    return np.column_stack((right, np.cross(forward, right), forward))


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--candidate', type=Path, required=True)
    ap.add_argument('--expected-sha256', required=True)
    ap.add_argument('--hand-weights', type=Path, required=True, help='Hash-bound hand-row mask and exact source-row positions, not a skin replacement.')
    ap.add_argument('--clip', required=True)
    ap.add_argument('--time', type=float, required=True)
    ap.add_argument('--out', type=Path, required=True)
    args = ap.parse_args()
    for name in ['candidate', 'hand_weights', 'out']:
        setattr(args, name, getattr(args, name).resolve())
    assert sha(args.candidate) == args.expected_sha256
    args.out.mkdir(parents=True, exist_ok=True)
    if (args.out / 'manifest.json').exists():
        raise FileExistsError(args.out / 'manifest.json')
    os.environ['RIG_CRITIC_RASTER_LIBRARY'] = str(ROOT / 'pipeline_tools/source_identity_raster.so')
    model = renderer.GLB(args.candidate)
    animation = next(i for i, a in enumerate(model.j['animations']) if a['name'] == args.clip)
    assert 0 <= args.time <= model.duration(animation)
    with np.load(args.hand_weights) as z:
        mask = z['accessor_row_mask'].astype(bool)
        assert np.array_equal(z['selected_rows'], np.flatnonzero(mask))
        assert np.array_equal(z['selected_positions'], model.pos[mask])
    referenced = np.zeros(len(model.pos), bool)
    referenced[np.unique(model.faces)] = True
    p, n = model.pose(animation, args.time)
    pose_path = args.out / 'serialized-pose.npz'
    np.savez_compressed(pose_path, positions=p, normals=n, time_s=np.array(args.time), animation_index=np.array(animation))
    proxy = SimpleNamespace(path=model.path, faces=model.faces, uv=model.uv, tex=model.tex,
                            pose=lambda *a, **k: (p, n))
    captures = []
    for side, sign in [('L', 1), ('R', -1)]:
        rows = np.flatnonzero(mask & referenced & (model.pos[:, 0] * sign > 0))
        for label, angle, elevation in [('palmar', 0, -65), ('dorsal', 0, 65), ('edge', 0, 0)]:
            b = basis(angle, elevation)
            projected = p[rows] @ b
            lo, hi = projected.min(0), projected.max(0)
            center = b @ ((lo + hi) / 2)
            span = max(.245, float(np.max(hi[:2] - lo[:2])) * 1.25)
            path = args.out / f'{side}-{label}.png'
            renderer.render(proxy, path, angle=angle, elevation=elevation, center=center, span=span,
                            size=(1100, 1100), caption=f'{args.clip} {args.time:.3f}s | serialized GLB | {side} {label}')
            captures.append({'side': side, 'view': label, 'path': rel(path), 'sha256': sha(path),
                             'camera': {'angle': angle, 'elevation': elevation, 'center_m': center.tolist(), 'span_m': span}})
    sheet = args.out / 'both-hands-six-views.jpg'
    renderer.sheet([ROOT / c['path'] for c in captures], sheet, columns=3, thumb=(660, 660))
    affected = mask[model.faces].any(1)
    events, stats = collision.scan(p, model.faces, affected)
    names = [model.j['nodes'][i]['name'] for i in model.skin['joints']]
    contexts = []
    for pair, event in events.items():
        context = finite_pair(p, model.faces, list(pair))
        influences = {}
        for fi in pair:
            mass = {}
            for j, w in zip(model.joints[model.faces[fi]].flat, model.weights[model.faces[fi]].flat):
                if w > 0:
                    mass[names[j]] = mass.get(names[j], 0.) + float(w) / 3
            influences[str(fi)] = dict(sorted(mass.items(), key=lambda x: -x[1]))
        contexts.append({'pair': list(pair), 'event': event, 'finite_context': context,
                         'rest_triangle_positions_m': model.pos[model.faces[list(pair)]].tolist(),
                         'posed_triangle_positions_m': p[model.faces[list(pair)]].tolist(),
                         'mean_named_skin_mass': influences})
    contexts.sort(key=lambda c: -c['finite_context']['maximum_minority_side_excursion_m'])
    event_path = args.out / 'all-hand-events.json.gz'
    with gzip.open(event_path, 'wt') as stream:
        json.dump({'scope': 'All hand-incident triangles against entire surface; all actual events retained',
                   'statistics': stats, 'contexts': contexts}, stream)
    report = {'status': 'ACTUAL_SERIALIZED_POSE_SCREEN_PENDING_VISUAL_CLASSIFICATION',
              'candidate': rel(args.candidate), 'candidate_sha256': sha(args.candidate),
              'clip': args.clip, 'time_s': args.time, 'animation_index': animation,
              'joint_count': len(model.skin['joints']), 'source_row_count': len(model.pos),
              'mask': {'path': rel(args.hand_weights), 'sha256': sha(args.hand_weights),
                       'rows': int(mask.sum()), 'referenced_rows': int((mask & referenced).sum()),
                       'affected_faces': int(affected.sum()), 'source_positions_exact': True},
              'pose': {'path': rel(pose_path), 'sha256': sha(pose_path),
                       'positions_array_sha256': hashlib.sha256(p.tobytes()).hexdigest(),
                       'normals_array_sha256': hashlib.sha256(n.tobytes()).hexdigest()},
              'statistics': stats, 'all_events': {'path': rel(event_path), 'sha256': sha(event_path)},
              'largest_finite_contexts': contexts[:20], 'captures': captures,
              'sheet': {'path': rel(sheet), 'sha256': sha(sheet)},
              'code': {rel(x): sha(x) for x in [Path(__file__), Path(renderer.__file__), Path(collision.__file__), ROOT / 'pipeline_tools/review_mcp_web_component.py']},
              'method': 'Actual stored GLB animation interpolation and skin. Captures cache that exact evaluated pose only; no analytic helper motion, pose substitution, hidden grounding or model edits.',
              'limitation': 'A single-pose screen. Finite-plane excursion describes local triangle straddling, not solid penetration depth. No full-motion quality verdict.'}
    assert sha(args.candidate) == args.expected_sha256
    (args.out / 'manifest.json').write_text(json.dumps(report, indent=2) + '\n')
    print(json.dumps({'out': rel(args.out), 'events': len(events), 'largest_finite_minority_m': contexts[0]['finite_context']['maximum_minority_side_excursion_m'] if contexts else 0.,
                      'top_pairs': [c['pair'] for c in contexts[:8]]}), flush=True)


if __name__ == '__main__':
    main()
