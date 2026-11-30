#!/usr/bin/env python3
"""Render frozen raw/grounded offline transition pairs with truthful timing.

All 39 saved poses per case are rendered exactly. Twelve explicitly marked
unmixed context poses extend entry/exit by 0.25 seconds, evaluated through the
same pinned mixer and checked against the actual named GLB clip. Raw and
declared-grounded surfaces share fixed cameras and the original floor.
Nonuniform PNG timestamps are encoded as variable-frame-rate video; decoded
presentation timestamps are checked at real speed and labelled 4x slow speed.
No arbitrary transition, game runtime, PBR or character-quality approval.
"""
from pathlib import Path
import argparse
import ctypes
import hashlib
import json
import math
import subprocess
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT / 'pipeline_tools/deps'), str(ROOT / 'pipeline_tools')]
import render_glb as glb
import offline_transition_mixer as mixer_module

ANGLES = [('front', 0), ('back', 180), ('left', -90), ('right', 90),
          ('front_quarter', 35), ('rear_quarter', 145)]


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def rel(path):
    return str(Path(path).resolve().relative_to(ROOT))


def array_sha(value):
    return hashlib.sha256(np.ascontiguousarray(value).tobytes()).hexdigest()


def descriptor(path):
    return {'path': rel(path), 'sha256': sha(path)}


def write(path, data):
    path = Path(path)
    temp = path.with_suffix(path.suffix + '.tmp')
    temp.write_text(json.dumps(data, indent=2, allow_nan=False) + '\n')
    temp.replace(path)


class GroundRenderer:
    """Same projection/background/raster as the reviewed v06 body captures."""
    def __init__(self, model, floor):
        self.model = model
        self.floor = floor
        self.lib = ctypes.CDLL(str(ROOT / 'pipeline_tools/deps/raster_ground.so'))
        self.faces = np.ascontiguousarray(model.faces, dtype=np.uint32)
        self.uv = np.ascontiguousarray(model.uv, dtype=np.float32)
        self.tex = np.ascontiguousarray(model.tex, dtype=np.uint8)
        self.font = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', 14)

    def render(self, positions, normals, angle, center, span, size, label):
        width, height = size
        az = math.radians(angle)
        forward = np.array([math.sin(az), 0., math.cos(az)])
        right = np.array([math.cos(az), 0., -math.sin(az)])
        scale = (height-55) / span
        output = np.empty((height, width, 3), np.uint8)
        output[:] = [32, 41, 54]
        floor_line = height/2 + (center[1]-self.floor)*scale
        if floor_line < height:
            output[max(0, int(math.ceil(floor_line))):] = [50, 63, 77]
        image = Image.fromarray(output)
        draw = ImageDraw.Draw(image)
        draw.line((0, floor_line, width, floor_line), fill=(175, 190, 207), width=2)
        for z in np.arange(-3., 4.001, .1):
            for x in [-.5, 0., .5]:
                ground = np.array([x, self.floor, z])
                pixel = float((ground-center) @ right*scale + width/2)
                if -2 <= pixel < width+2:
                    draw.line((pixel, floor_line, pixel, floor_line+6), fill=(113, 133, 155))
        output = np.ascontiguousarray(image, dtype=np.uint8)
        projected = np.column_stack(((positions-center) @ right*scale + width/2,
                                     -(positions[:, 1]-center[1])*scale + height/2,
                                     -(positions-center) @ forward))
        pp = np.ascontiguousarray(projected, dtype=np.float32)
        nn = np.ascontiguousarray(normals, dtype=np.float32)
        self.lib.raster(width, height, len(pp), glb.ptr(pp), glb.ptr(nn), glb.ptr(self.uv),
                        len(self.faces), glb.ptr(self.faces), self.tex.shape[1], self.tex.shape[0],
                        glb.ptr(self.tex), glb.ptr(output))
        image = Image.fromarray(output)
        draw = ImageDraw.Draw(image)
        draw.rectangle((0, 0, width, 30), fill='#111925')
        draw.text((8, 7), label, font=self.font, fill='white')
        return image, projected


def coverage(projected, rows, size):
    xy = projected[rows, :2]
    lo, hi = xy.min(0), xy.max(0)
    width, height = size
    return {'min_pixels': lo.tolist(), 'max_pixels': hi.tolist(),
            'inside_image_below_caption': bool(lo[0] >= 0 and hi[0] < width and lo[1] >= 30 and hi[1] < height)}


def paired_image(renderer, raw, grounded, normals, view, label):
    images, bounds = [], []
    for mode, positions in [('RAW', raw), ('GROUNDED', grounded)]:
        image, projected = renderer.render(positions, normals, view['angle'], np.asarray(view['center']),
                                           view['span'], tuple(view['size']), label.replace('{mode}', mode))
        bound = coverage(projected, view['rows'], tuple(view['size']))
        assert bound['inside_image_below_caption'], (mode, view['name'], bound)
        images.append(image)
        bounds.append({'mode': mode, **bound})
    pair = Image.new('RGB', (images[0].width*2, images[0].height))
    pair.paste(images[0], (0, 0))
    pair.paste(images[1], (images[0].width, 0))
    return pair, bounds


def encode(files, elapsed, output, speed_factor):
    """Encode exact nonuniform timestamps, then verify decoded frame PTS."""
    ticks = np.rint((np.asarray(elapsed)-elapsed[0])*960).astype(np.int64)
    assert np.max(np.abs(ticks/960-(np.asarray(elapsed)-elapsed[0]))) < 1e-10
    concat = output.with_suffix('.ffconcat')
    lines = ['ffconcat version 1.0']
    for i, path in enumerate(files):
        lines += [f"file '{path.resolve()}'", 'option framerate 960']
        if i+1 < len(files):
            lines.append(f'duration {(ticks[i+1]-ticks[i])/960:.15f}')
        else:
            lines.append(f'duration {1/24:.15f}')
    # The concat demuxer needs a terminal marker to give the last real sample
    # a positive display duration through the filter/MP4 path. This repeats
    # the final image only; it does not invent a later animation pose.
    lines += [f"file '{files[-1].resolve()}'", 'option framerate 960']
    concat.write_text('\n'.join(lines) + '\n')
    label = 'REAL TIME + final hold | headers show source seconds' if speed_factor == 1 else '4x SLOW + final hold | headers show source seconds'
    filters = f"setpts={speed_factor}*PTS,drawtext=fontfile=/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf:text='{label}':fontcolor=white:fontsize=18:x=10:y=h-25:box=1:boxcolor=0x111925@0.90"
    command = ['ffmpeg', '-y', '-loglevel', 'error', '-f', 'concat', '-safe', '0', '-i', str(concat),
               '-vf', filters, '-fps_mode', 'vfr', '-enc_time_base', '1:960', '-video_track_timescale', '96000',
               '-c:v', 'libx264', '-x264-params', f'fps={120//speed_factor}/1:force-cfr=0', '-bf', '0',
               '-threads', '1', '-preset', 'fast', '-crf', '19', '-pix_fmt', 'yuv420p',
               '-movflags', '+faststart', str(output)]
    subprocess.run(command, check=True)
    decoded = json.loads(subprocess.check_output(['ffprobe', '-v', 'error', '-select_streams', 'v:0',
                                                  '-show_frames', '-show_entries', 'frame=best_effort_timestamp_time',
                                                  '-of', 'json', str(output)]))['frames']
    pts = np.asarray([float(f['best_effort_timestamp_time']) for f in decoded])
    expected = ticks/960*speed_factor
    assert len(pts) in (len(files), len(files)+1)
    residual = float(np.max(np.abs(pts[:len(files)]-expected)))
    assert residual <= 1e-6
    if len(pts) > len(files):
        assert abs(pts[-1] - (ticks[-1]/960 + 1/24)*speed_factor) <= 1e-6
    return {**descriptor(output), 'display_time_multiplier': speed_factor, 'frame_count': len(files),
            'decoded_frame_pts_s': pts.tolist(), 'decoded_frame_count_including_terminal_marker': len(pts),
            'maximum_pts_error_s': residual,
            'nonuniform_source_timing_preserved': True, 'label': label,
            'b_frame_reordering_disabled': True, 'nominal_encoder_clock_hz': 120//speed_factor,
            'last_sample_display_note': 'The last real sample has an explicit 1/24 source-second still hold (scaled by playback multiplier), followed by a repeated image duration marker. It remains the same labelled source time; no unrecorded motion is implied.',
            'terminal_hold_display_seconds': speed_factor/24}


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--candidate', type=Path, required=True)
    ap.add_argument('--expected-sha256', required=True)
    ap.add_argument('--raw-manifest', type=Path, required=True)
    ap.add_argument('--grounded-manifest', type=Path, required=True)
    ap.add_argument('--case', required=True)
    ap.add_argument('--out', type=Path, required=True)
    args = ap.parse_args()
    for k in ['candidate', 'raw_manifest', 'grounded_manifest', 'out']:
        setattr(args, k, getattr(args, k).resolve())
    assert sha(args.candidate) == args.expected_sha256
    raw_manifest = json.loads(args.raw_manifest.read_text())
    grounded_manifest = json.loads(args.grounded_manifest.read_text())
    assert raw_manifest['candidateSha256'] == grounded_manifest['candidateSha256'] == args.expected_sha256
    assert grounded_manifest['rawManifestSha256'] == sha(args.raw_manifest)
    raw_case = next(c for c in raw_manifest['cases'] if c['directory'] == args.case)
    ground_case = next(c for c in grounded_manifest['cases'] if c['directory'] == args.case)
    raw_path = args.raw_manifest.parent / args.case / raw_case['arrayFile']
    ground_path = args.grounded_manifest.parent / args.case / ground_case['correctedArchive']
    assert sha(raw_path) == raw_case['arraySha256']
    assert sha(ground_path) == ground_case['correctedArchiveSha256']
    args.out.mkdir(parents=True, exist_ok=True)
    if (args.out / 'manifest.json').exists() or (args.out / 'worst-sole-manifest.json').exists():
        raise FileExistsError(args.out)
    with np.load(raw_path) as z:
        raw_positions = z['positions'].copy()
        normals = z['normals'].copy()
        saved_times = z['elapsed_times'].copy()
        from_times = z['from_clip_times'].copy()
        to_times = z['to_clip_times'].copy()
        blend = z['blend_weights'].copy()
        used = z['referenced_vertex_indices'].copy()
    with np.load(ground_path) as z:
        grounded_positions = z['positions'].copy()
        assert np.array_equal(normals, z['normals'])
        assert np.array_equal(saved_times, z['elapsed_times'])
        lifts = z['ground_lift_y'].copy()
        soles = z['sole_candidate_indices'].copy()
    correction_error = float(np.max(np.abs(grounded_positions-raw_positions-lifts[:, None, None]*np.array([0., 1., 0.]))))
    assert correction_error < 1e-12
    assert len(saved_times) == 39
    floor = float(raw_manifest['floorY'])
    assert floor == grounded_manifest['floorY']
    model = glb.GLB(args.candidate)
    assert np.array_equal(np.unique(model.faces), used)
    mixer = mixer_module.OfflineMixer(model)
    renderer = GroundRenderer(model, floor)
    rest, _ = model.pose()
    lo, hi = rest[used].min(0), rest[used].max(0)
    height = float(hi[1]-lo[1])
    center = (lo+hi)/2
    leg_rows = used[model.pos[used, 1] <= 0.]
    views = []
    for name, angle in ANGLES:
        views.append({'name': name, 'angle': angle, 'center': center.tolist(), 'span': height*1.18,
                      'size': [700, 800], 'rows': used})
    for name, angle in ANGLES[:4]:
        point = center.copy()
        point[1] = floor+height*.255
        views.append({'name': 'legs_'+name, 'angle': angle, 'center': point.tolist(), 'span': height*.64,
                      'size': [800, 800], 'rows': leg_rows})
    for view in views:
        (args.out / view['name']).mkdir(exist_ok=True)
    first, second, phase = raw_case['fromClip'], raw_case['toClip'], raw_case['initialPhaseBothClips']
    short = first[0]+'>'+second[0]+' p'+str(phase)
    code_files = [Path(__file__), Path(glb.__file__), Path(mixer_module.__file__),
                  ROOT / 'pipeline_tools/deps/raster_ground.cpp', ROOT / 'pipeline_tools/deps/raster_ground.so',
                  ROOT / 'pipeline_tools/deps/raster_ground.provenance.json']
    input_files = [args.candidate, args.raw_manifest, args.grounded_manifest, raw_path, ground_path]
    initial = {rel(p): sha(p) for p in input_files+code_files}
    common = {'candidate_sha256': args.expected_sha256, 'case': args.case,
              'from_clip': first, 'to_clip': second, 'initial_phase_both_clips': phase,
              'floor_y_m': floor, 'inputs': [descriptor(p) for p in input_files],
              'code': [descriptor(p) for p in code_files],
              'grounding': {'formula': grounded_manifest['formula'], 'smoothing_half_width_m': grounded_manifest['smoothingHalfWidthMetres'],
                            'saved_translation_residual_max_m': correction_error, 'normals_unchanged': True},
              'rendering': 'Original UV/base-color and exact saved skinned surfaces with fixed floor and cameras. Raw left; declared grounded right. Textured CPU rendering, not native PBR certification.',
              'scope': 'Only the four declared offline mixer cases. No arbitrary phase or runtime claim. V07 cap material remains diagnostic pending UV repair.'}

    # Magnified real floor witness, with all four established leg directions.
    minima = raw_positions[:, used, 1].min(1)
    worst = int(np.argmin(minima))
    vertex = int(used[np.argmin(raw_positions[worst, used, 1])])
    sign = 1 if model.pos[vertex, 0] >= 0 else -1
    foot_rows = soles[model.pos[soles, 0]*sign > 0]
    witness_records = []
    for name, angle in ANGLES[:4]:
        az = math.radians(angle)
        right = np.array([math.cos(az), 0., -math.sin(az)])
        forward = np.array([math.sin(az), 0., math.cos(az)])
        b = np.column_stack((right, np.array([0., 1., 0.]), forward))
        xyz = np.concatenate([raw_positions[worst, foot_rows], grounded_positions[worst, foot_rows]]) @ b
        low, high = xyz.min(0), xyz.max(0)
        point = b @ ((low+high)/2)
        span = max(float(np.max(high[:2]-low[:2]))*1.25, .32)
        view = {'name': 'sole_'+name, 'angle': angle, 'center': point.tolist(), 'span': span, 'size': [1000, 1000], 'rows': foot_rows}
        label = short+' | {mode} | sole '+name+f' | t={saved_times[worst]:+.6f}s'
        image, bounds = paired_image(renderer, raw_positions[worst], grounded_positions[worst], normals[worst], view, label)
        path = args.out / f'worst-sole-{name}.png'
        glb.save_image(image, path)
        witness_records.append({**descriptor(path), 'view': name, 'bounds': bounds,
                                'camera': {k: v for k, v in view.items() if k != 'rows'}})
    write(args.out / 'worst-sole-manifest.json', {**common, 'elapsed_s': float(saved_times[worst]), 'saved_pose_index': worst,
                                                'minimum_vertex': vertex, 'raw_minimum_relative_floor_m': float(minima[worst]-floor),
                                                'declared_lift_y_m': float(lifts[worst]), 'captures': witness_records})
    print(json.dumps({'case': args.case, 'stage': 'worst_sole_ready', 'elapsed_s': float(saved_times[worst]), 'raw_floor_m': float(minima[worst]-floor)}), flush=True)

    before = np.arange(-6, 0)/24
    after = .2 + np.arange(1, 7)/24
    plan = [(float(t), 'context', None) for t in before]
    plan += [(float(t), 'frozen_saved_pose', i) for i, t in enumerate(saved_times)]
    plan += [(float(t), 'context', None) for t in after]
    plan.sort()
    assert len(plan) == 51
    frames = []
    context_max_error = 0.
    files = {v['name']: [] for v in views}
    for frame, (elapsed, origin, stored) in enumerate(plan):
        if stored is not None:
            raw, grounded, normal = raw_positions[stored], grounded_positions[stored], normals[stored]
            ft, tt, weight, lift = float(from_times[stored]), float(to_times[stored]), float(blend[stored]), float(lifts[stored])
        else:
            pose = mixer.evaluate(first, second, phase, elapsed)
            raw, normal = pose['positions'], pose['normals']
            ft, tt, weight = pose['from_time'], pose['to_time'], pose['weight']
            assert weight in (0., 1.)
            expected, expected_n = model.pose(mixer.animations[first if weight == 0 else second], ft if weight == 0 else tt)
            error = max(float(np.max(np.abs(raw-expected))), float(np.max(np.abs(normal-expected_n))))
            assert error < 1e-11
            context_max_error = max(context_max_error, error)
            lift = float(mixer_module.smooth_floor_lift(floor-float(raw[soles, 1].min()), grounded_manifest['smoothingHalfWidthMetres']))
            grounded = raw.copy()
            grounded[:, 1] += lift
        record = {'frame': frame, 'elapsed_s': elapsed, 'origin': origin, 'saved_pose_index': stored,
                  'from_clip_time_s': ft, 'to_clip_time_s': tt, 'blend_weight': weight, 'ground_lift_y_m': lift,
                  'raw_positions_sha256': array_sha(raw), 'grounded_positions_sha256': array_sha(grounded),
                  'normals_sha256': array_sha(normal),
                  'raw_whole_surface_floor_min_m': float(raw[used, 1].min()-floor),
                  'grounded_whole_surface_floor_min_m': float(grounded[used, 1].min()-floor), 'captures': []}
        for view in views:
            label = short+' | {mode} | '+view['name']+f' | t={elapsed:+.6f}s'
            image, bounds = paired_image(renderer, raw, grounded, normal, view, label)
            path = args.out / view['name'] / f'{frame:04d}.png'
            glb.save_image(image, path)
            files[view['name']].append(path)
            record['captures'].append({**descriptor(path), 'view': view['name'], 'bounds': bounds})
        frames.append(record)
        if frame % 10 == 0 or frame+1 == len(plan):
            write(args.out / 'capture-progress.json', {**common, 'stage': 'frames', 'completed': frame+1, 'required': len(plan), 'views_per_pose': len(views)})
            print(json.dumps({'case': args.case, 'stage': 'frames', 'completed': frame+1, 'required': len(plan)}), flush=True)
    outputs = []
    elapsed = [x[0] for x in plan]
    for view in views:
        folder = args.out / view['name']
        sheets = []
        for start in range(0, len(plan), 24):
            last = min(start+24, len(plan))
            path = folder / f'chronological-{start:04d}-{last-1:04d}.jpg'
            glb.sheet(files[view['name']][start:last], path, columns=4, thumb=(560, 320))
            sheets.append({**descriptor(path), 'first_frame': start, 'last_frame': last-1})
        normal = encode(files[view['name']], elapsed, folder/'real-time.mp4', 1)
        slow = encode(files[view['name']], elapsed, folder/'4x-slow.mp4', 4)
        outputs.append({'view': view['name'], 'camera': {k: v for k, v in view.items() if k != 'rows'},
                        'coverage_row_count': len(view['rows']), 'coverage_row_ids_sha256': array_sha(view['rows']),
                        'videos': [normal, slow], 'chronological_sheets': sheets})
        print(json.dumps({'case': args.case, 'stage': 'view_encoded', 'view': view['name']}), flush=True)
    final = {rel(p): sha(p) for p in input_files+code_files}
    assert final == initial
    report = {**common, 'status': 'FROZEN_TRANSITION_CAPTURE_COMPLETE_PENDING_INDEPENDENT_REVIEW',
              'saved_pose_count': 39, 'additional_context_pose_count': 12, 'frames_per_view': len(plan), 'paired_view_count': len(views),
              'individual_raw_grounded_captures': len(plan)*len(views)*2,
              'elapsed_times_s': elapsed, 'frames': frames, 'views': outputs,
              'all_coverage_checks_passed': True, 'all_decoded_video_timestamps_match_source_timing': True,
              'context_scope': 'Twelve additional unmixed pre/post poses from the actual named clips. They are explicitly distinguished from the 39 frozen transition poses in the surface scan; no extra mixed pose is invented.',
              'maximum_context_pose_reference_error': context_max_error,
              'saved_pose_arrays_modified': False, 'candidate_modified': False, 'all_input_and_code_hashes_unchanged': True,
              'worst_sole_manifest': descriptor(args.out/'worst-sole-manifest.json'),
              'quality_approval': 'NONE_BY_CAPTURE_IMPLEMENTATION'}
    write(args.out / 'manifest.json', report)
    print(json.dumps({'case': args.case, 'stage': 'complete', 'manifest': rel(args.out/'manifest.json')}), flush=True)


if __name__ == '__main__':
    main()
