#!/usr/bin/env python3
"""Render a complete hand clip directly from a frozen serialized GLB.

The pinned GLB reader evaluates stored local channels, hierarchy and skin,
including all baked helper tracks. No authoring functions or virtual helper
rules are used. Fixed cameras fit every captured pose plus a 120 Hz envelope
sample and exact diagnostic phases. All referenced hand rows and a declared
source-space cuff context are checked against the actual pixel projection.
"""
from pathlib import Path
from types import SimpleNamespace
import argparse
import hashlib
import json
import os
import subprocess
import sys
import time
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'pipeline_tools/deps'))
import render_glb as renderer

PHASES = {
    'FingerProbe': [0., .5, 1.1, 1.7, 2.3, 2.9, 3.5, 4.1, 4.7, 5.3, 5.9, 7.1, 8.],
    'HandRanges': [0., .9, 1.6, 1.8, 2.7, 3.6, 3.8, 4.4, 5.2, 5.3925, 5.60, 5.70, 5.75,
                   5.80, 5.90, 6.3, 6.4925, 6.70, 6.80, 6.85, 6.90, 7.00, 7.4, 8.4],
}


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def array_sha(array):
    return hashlib.sha256(np.ascontiguousarray(array).tobytes()).hexdigest()


def rel(path):
    return str(Path(path).resolve().relative_to(ROOT))


def write(path, value):
    path = Path(path)
    tmp = path.with_suffix(path.suffix + '.tmp')
    tmp.write_text(json.dumps(value, indent=2, allow_nan=False) + '\n')
    tmp.replace(path)


def camera_basis(angle, elevation):
    az, el = np.deg2rad([angle, elevation])
    direction = np.array([np.sin(az) * np.cos(el), np.sin(el), np.cos(az) * np.cos(el)])
    right = np.cross([0., 1., 0.], direction)
    right /= np.linalg.norm(right)
    return np.column_stack((right, np.cross(direction, right), direction))


def pixel_bounds(p, view, rows, size):
    width, height = size
    projected = (p[rows] - view['center']) @ view['basis']
    scale = (height - 65) / view['span']
    xy = np.c_[projected[:, 0] * scale + width / 2, -projected[:, 1] * scale + height / 2]
    lo, hi = xy.min(0), xy.max(0)
    return {'min_pixels': lo.tolist(), 'max_pixels': hi.tolist(),
            'inside_image_below_caption': bool(lo[0] >= 0 and hi[0] < width and lo[1] >= 48 and hi[1] < height)}


def camera_record(view):
    return {k: view[k] for k in ['side', 'view', 'angle', 'elevation', 'center', 'span', 'hand_row_count',
                                  'context_row_count', 'hand_row_ids_sha256', 'context_row_ids_sha256']}


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--candidate', type=Path, required=True)
    ap.add_argument('--expected-sha256', required=True)
    ap.add_argument('--hand-mask', type=Path, required=True, help='Frozen row/position mask; never substituted for GLB skin.')
    ap.add_argument('--clip', choices=list(PHASES), required=True)
    ap.add_argument('--out', type=Path, required=True)
    ap.add_argument('--fps', type=int, default=24)
    ap.add_argument('--envelope-rate', type=int, default=120)
    args = ap.parse_args()
    assert args.fps >= 24 and args.envelope_rate >= 120
    for key in ['candidate', 'hand_mask', 'out']:
        setattr(args, key, getattr(args, key).resolve())
    initial_hash = sha(args.candidate)
    assert initial_hash == args.expected_sha256
    args.out.mkdir(parents=True, exist_ok=True)
    if (args.out / 'manifest.json').exists() or (args.out / 'exact-phases-manifest.json').exists():
        raise FileExistsError('Capture output already contains a frozen manifest: ' + str(args.out))
    os.environ['RIG_CRITIC_RASTER_LIBRARY'] = str(ROOT / 'pipeline_tools/source_identity_raster.so')
    model = renderer.GLB(args.candidate)
    animation = next(i for i, a in enumerate(model.j['animations']) if a['name'] == args.clip)
    duration = model.duration(animation)
    times = np.unique(np.r_[np.arange(0, duration, 1 / args.fps), duration])
    exact_times = np.unique(np.r_[PHASES[args.clip], duration])
    assert exact_times[-1] <= duration + 1e-7
    envelope_times = np.unique(np.r_[np.linspace(0, duration, int(np.ceil(duration * args.envelope_rate)) + 1), times, exact_times])
    with np.load(args.hand_mask) as z:
        mask = z['accessor_row_mask'].astype(bool)
        assert np.array_equal(z['selected_rows'], np.flatnonzero(mask))
        assert np.array_equal(z['selected_positions'], model.pos[mask])
    referenced = np.zeros(len(model.pos), bool)
    referenced[np.unique(model.faces)] = True
    views = []
    for side, sign in [('L', 1), ('R', -1)]:
        hand = np.flatnonzero(mask & referenced & (model.pos[:, 0] * sign > 0))
        # Framing only: this box includes the wrist/cuff and does not select
        # skin ownership, modify the model, or exclude any collision surface.
        context = np.flatnonzero(referenced & (model.pos[:, 0] * sign >= .58))
        assert set(hand).issubset(set(context))
        for label, angle, elevation in [('palmar', 0, -65), ('oblique', sign * 35, -20), ('edge', 0, 0)]:
            folder = args.out / f'{side}_{label}'
            folder.mkdir(exist_ok=True)
            views.append({'side': side, 'view': label, 'angle': angle, 'elevation': elevation,
                          'basis': camera_basis(angle, elevation), 'hand_rows': hand, 'context_rows': context,
                          'hand_row_count': len(hand), 'context_row_count': len(context),
                          'hand_row_ids_sha256': array_sha(hand.astype('<i8')),
                          'context_row_ids_sha256': array_sha(context.astype('<i8')),
                          'bounds_min': np.full(3, np.inf), 'bounds_max': np.full(3, -np.inf), 'folder': folder})
    code = {rel(p): sha(p) for p in [Path(__file__), Path(renderer.__file__), ROOT / 'pipeline_tools/source_identity_raster.so']}
    common = {'candidate': rel(args.candidate), 'candidate_sha256': initial_hash,
              'clip': args.clip, 'animation_index': animation, 'duration_s': duration,
              'joint_count': len(model.skin['joints']), 'source_row_count': len(model.pos),
              'hand_mask': {'path': rel(args.hand_mask), 'sha256': sha(args.hand_mask),
                            'declared_rows': int(mask.sum()), 'referenced_rows': int((mask & referenced).sum()),
                            'selected_source_positions_exact': True},
              'code': code, 'method': 'Direct stored GLB interpolation and skin, including baked helper channels. Rendering reuses only the exact GLB.pose result at that frame; no analytic helper surrogate.',
              'renderer_scope': 'Actual textured CPU triangle rendering; native PBR and independent geometry/collision review are separate.',
              'review_status': 'CAPTURE_EVIDENCE_PENDING_INDEPENDENT_REVIEW'}
    t0 = time.monotonic()
    for i, t in enumerate(envelope_times):
        p, _ = model.pose(animation, float(t))
        for view in views:
            xyz = p[view['context_rows']] @ view['basis']
            view['bounds_min'] = np.minimum(view['bounds_min'], xyz.min(0))
            view['bounds_max'] = np.maximum(view['bounds_max'], xyz.max(0))
        if i % 120 == 0 or i + 1 == len(envelope_times):
            print(json.dumps({'clip': args.clip, 'stage': 'camera_envelope', 'completed': i + 1, 'required': len(envelope_times)}), flush=True)
    for view in views:
        projected_center = (view['bounds_min'] + view['bounds_max']) / 2
        view['center'] = (view['basis'] @ projected_center).tolist()
        view['span'] = max(.255, float(np.max(view['bounds_max'][:2] - view['bounds_min'][:2])) * 1.20)
    framing = {'method': 'Fixed camera envelope over all referenced hand-mask rows plus source-X cuff context (outward X >= 0.58 m). All actual render times, diagnostic phases and at least 120 Hz uniform pose samples are included. Twenty percent span padding; every rendered pose has a separate exact pixel bound check.',
               'envelope_sample_count': len(envelope_times), 'envelope_times_s': envelope_times.tolist(),
               'uniform_envelope_rate_min_hz': args.envelope_rate, 'cameras': [camera_record(v) for v in views],
               'continuous_time_bound_claimed': False}

    def capture(t, label, size):
        p, n = model.pose(animation, float(t))
        proxy = SimpleNamespace(path=model.path, faces=model.faces, uv=model.uv, tex=model.tex,
                                pose=lambda *a, **k: (p, n))
        frame = {'time_s': float(t), 'positions_sha256': array_sha(p), 'normals_sha256': array_sha(n), 'captures': []}
        for view in views:
            path = view['folder'] / f'{label}.png'
            renderer.render(proxy, path, angle=view['angle'], elevation=view['elevation'],
                            center=np.asarray(view['center']), span=view['span'], size=size,
                            caption=f'v07 | {args.clip} | {view["side"]} {view["view"]} | {t:.4f}s')
            hb = pixel_bounds(p, view, view['hand_rows'], size)
            cb = pixel_bounds(p, view, view['context_rows'], size)
            assert hb['inside_image_below_caption'] and cb['inside_image_below_caption']
            frame['captures'].append({'view': view['side'] + '_' + view['view'], 'path': rel(path),
                                      'sha256': sha(path), 'hand_coverage': hb, 'wrist_cuff_context_coverage': cb})
        return frame

    exact = [capture(float(t), f'phase-{t:.4f}', (1000, 1000)) for t in exact_times]
    exact_sheets = []
    for view in views:
        name = view['side'] + '_' + view['view']
        files = [ROOT / next(c['path'] for c in phase['captures'] if c['view'] == name) for phase in exact]
        for start in range(0, len(files), 12):
            path = view['folder'] / f'exact-phases-{start:02d}-{min(start + 11, len(files)-1):02d}.jpg'
            renderer.sheet(files[start:start+12], path, columns=4, thumb=(420, 420))
            exact_sheets.append({'view': name, 'path': rel(path), 'sha256': sha(path), 'times_s': exact_times[start:start+12].tolist()})
    exact_manifest = {**common, 'framing': framing, 'exact_phases': exact, 'sheets': exact_sheets}
    write(args.out / 'exact-phases-manifest.json', exact_manifest)
    print(json.dumps({'clip': args.clip, 'stage': 'exact_phases_ready', 'manifest': rel(args.out / 'exact-phases-manifest.json'), 'poses': len(exact), 'views': len(views)}), flush=True)

    frames = []
    for i, t in enumerate(times):
        frame = capture(float(t), f'{i:04d}', (760, 760))
        frame['frame'] = i
        frames.append(frame)
        if i % 24 == 0 or i + 1 == len(times):
            write(args.out / 'capture-progress.json', {**common, 'stage': 'full_cycle', 'completed_poses': i+1, 'required_poses': len(times), 'captures_completed': (i+1)*len(views)})
            print(json.dumps({'clip': args.clip, 'stage': 'full_cycle', 'completed': i + 1, 'required': len(times), 'views': len(views)}), flush=True)
    outputs = []
    for view in views:
        folder = view['folder']
        video = folder / 'full-cycle.mp4'
        subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-framerate', str(args.fps), '-i', str(folder / '%04d.png'),
                        '-c:v', 'libx264', '-threads', '1', '-preset', 'fast', '-crf', '19', '-pix_fmt', 'yuv420p', '-movflags', '+faststart', str(video)], check=True)
        probe = json.loads(subprocess.check_output(['ffprobe', '-v', 'error', '-count_frames', '-select_streams', 'v:0',
                                                   '-show_entries', 'stream=width,height,nb_read_frames,avg_frame_rate,duration', '-of', 'json', str(video)]))['streams'][0]
        assert int(probe['nb_read_frames']) == len(times)
        sheets = []
        for start in range(0, len(times), 24):
            last = min(start + 24, len(times))
            path = folder / f'chronological-{start:04d}-{last-1:04d}.jpg'
            renderer.sheet([folder / f'{i:04d}.png' for i in range(start, last)], path, columns=6, thumb=(260, 260))
            sheets.append({'path': rel(path), 'sha256': sha(path), 'first_frame': start, 'last_frame': last-1})
        outputs.append({**camera_record(view), 'video': {'path': rel(video), 'sha256': sha(video), 'ffprobe': probe}, 'chronological_sheets': sheets})
    assert sha(args.candidate) == initial_hash
    report = {**common, 'framing': framing, 'frame_rate_hz': args.fps, 'frame_times_s': times.tolist(),
              'frames_per_view': len(times), 'view_count': len(views), 'capture_count': len(times)*len(views),
              'endpoint_included': True, 'playback_note': 'Every regular 24 Hz sample plus the exact final endpoint is retained; the endpoint is displayed as the final video frame.',
              'frames': frames, 'views': outputs,
              'exact_phases_manifest': {'path': rel(args.out / 'exact-phases-manifest.json'), 'sha256': sha(args.out / 'exact-phases-manifest.json')},
              'all_captured_hand_and_wrist_context_rows_inside_image': True, 'candidate_hash_unchanged': True,
              'elapsed_seconds': time.monotonic() - t0}
    write(args.out / 'manifest.json', report)
    print(json.dumps({'clip': args.clip, 'stage': 'complete', 'manifest': rel(args.out / 'manifest.json'), 'frames_per_view': len(times), 'views': len(views)}), flush=True)


if __name__ == '__main__':
    main()
