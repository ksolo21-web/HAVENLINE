"""Assemble actual rendered full-cycle videos into a four-angle review.

This changes only video layout. It does not generate character imagery, alter
motion, or imply that the source clips have passed their independent review.
"""
from pathlib import Path
import argparse
import concurrent.futures
import hashlib
import json
import subprocess


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--walk', type=Path, required=True)
    parser.add_argument('--run', type=Path, required=True)
    parser.add_argument('--candidate', type=Path, required=True)
    parser.add_argument('--out', type=Path, required=True)
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    views = ['front', 'right', 'back', 'front_quarter']

    def compose(label, folder):
        inputs = [folder / (view + '.mp4') for view in views]
        if not all(p.is_file() for p in inputs):
            raise FileNotFoundError(inputs)
        target = args.out / (label + '-four-angles.mp4')
        command = ['ffmpeg', '-y', '-loglevel', 'error']
        for path in inputs:
            command += ['-stream_loop', '-1', '-i', str(path)]
        filters = ';'.join(
            f'[{i}:v]fps=30,scale=432:512,setsar=1[v{i}]' for i in range(4)
        ) + ';[v0][v1][v2][v3]xstack=inputs=4:layout=0_0|432_0|0_512|432_512[out]'
        command += ['-filter_complex', filters, '-map', '[out]', '-t', '4',
                    '-an', '-c:v', 'libx264', '-crf', '19', '-pix_fmt',
                    'yuv420p', str(target)]
        subprocess.run(command, check=True)
        return target, inputs

    with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:
        jobs = [pool.submit(compose, 'Walk', args.walk),
                pool.submit(compose, 'Run', args.run)]
        clips = [job.result() for job in jobs]
    concat = args.out / 'concat.txt'
    concat.write_text(''.join(f"file '{p.name}'\n" for p, _ in clips))
    target = args.out / 'Havenline-Character1-Rig-Motion-Review.mp4'
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-f', 'concat',
                    '-safe', '0', '-i', str(concat), '-c', 'copy', str(target)],
                   check=True)
    probe = subprocess.check_output([
        'ffprobe', '-v', 'error', '-select_streams', 'v:0',
        '-show_entries', 'stream=width,height,nb_frames,r_frame_rate:format=duration',
        '-of', 'json', str(target)], text=True)
    report = {
        'candidate_sha256': hashlib.sha256(args.candidate.read_bytes()).hexdigest(),
        'video': str(target),
        'sha256': hashlib.sha256(target.read_bytes()).hexdigest(),
        'source_videos': [str(p) for _, paths in clips for p in paths],
        'layout': ['front', 'right side', 'back', 'front three-quarter'],
        'composition': 'Four seconds of repeated Walk cycles, then four seconds of repeated Run cycles; original source motion unchanged.',
        'probe': json.loads(probe),
        'approval': 'See independent current-candidate review; video assembly is not approval.'
    }
    (args.out / 'video-provenance.json').write_text(json.dumps(report, indent=2) + '\n')
    print(json.dumps(report, indent=2))


if __name__ == '__main__':
    main()
