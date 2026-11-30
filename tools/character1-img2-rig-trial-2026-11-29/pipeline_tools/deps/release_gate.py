"""Fail closed on missing whole-rig review coverage. Never assigns visual scores."""
import argparse
import hashlib
import json
import struct
from pathlib import Path

PART_CHECKS = ('transforms', 'deformation', 'clearance', 'temporal')
CLIP_CHECKS = ('loop_continuity', 'contact', 'motion_intent')
GLOBAL_CHECKS = ('preservation', 'skeleton_integrity', 'animation_integrity', 'export_integrity')


def validate(ledger, base):
    errors = []
    candidate = ledger.get('candidate', {})
    path = Path(candidate.get('path', ''))
    if not path.is_absolute():
        path = base / path
    if not path.is_file():
        return ['Candidate file is missing.']
    data = path.read_bytes()
    if hashlib.sha256(data).hexdigest() != candidate.get('sha256'):
        errors.append('Candidate hash mismatch: review does not identify current bytes.')
    if path.suffix.lower() != '.glb':
        return errors + ['Unsupported inventory format: obtain authoritative importer coverage.']
    try:
        magic, version, length = struct.unpack_from('<III', data)
        count, kind = struct.unpack_from('<II', data, 12)
        if (magic, version, length, kind) != (0x46546C67, 2, len(data), 0x4E4F534A):
            raise ValueError('Invalid GLB header')
        model = json.loads(data[20:20 + count])
        joints = {model['nodes'][n].get('name', f'node:{n}')
                  for skin in model.get('skins', []) for n in skin['joints']}
        actual_clips = [a.get('name', f'animation:{i}') for i, a in enumerate(model.get('animations', []))]
    except (ValueError, KeyError, IndexError, struct.error) as exc:
        return errors + [f'Invalid GLB inventory: {exc}']
    if len(actual_clips) != len(set(actual_clips)):
        errors.append('Duplicate clip names need unique inventory identifiers.')
    clips = ledger.get('clips', [])
    if sorted(clips) != sorted(actual_clips) or not clips:
        errors.append('Clip inventory does not exactly cover all supplied animations.')
    parts = ledger.get('parts', [])
    ids = [p.get('id') for p in parts]
    if not ids or any(not x or x == '*' for x in ids) or len(ids) != len(set(ids)):
        errors.append('Part IDs are missing, duplicate or invalid.')
    mapped = {j for p in parts for j in p.get('joints', [])}
    if joints - mapped:
        errors.append('Unmapped joints: ' + ', '.join(sorted(joints - mapped)))
    if mapped - joints:
        errors.append('Unknown mapped joints: ' + ', '.join(sorted(mapped - joints)))
    required = {(p, clip, check) for p in ids for clip in clips for check in PART_CHECKS}
    required |= {('*', clip, check) for clip in clips for check in CLIP_CHECKS}
    required |= {('*', '*', check) for check in GLOBAL_CHECKS}
    seen = set()
    for row in ledger.get('checks', []):
        key = (row.get('part'), row.get('clip'), row.get('check'))
        label = '/'.join(str(x) for x in key)
        if key in seen:
            errors.append('Duplicate review row: ' + label)
        seen.add(key)
        if row.get('status') != 'PASS':
            errors.append('Unpassed review row: ' + label)
        evidence = row.get('evidence', [])
        if not isinstance(evidence, list) or not evidence:
            errors.append('Missing evidence: ' + label)
            continue
        for item in evidence:
            if not isinstance(item, str):
                errors.append('Evidence must be a file path: ' + label)
                continue
            file = Path(item)
            if not file.is_absolute():
                file = base / file
            if not file.is_file() or file.stat().st_size == 0:
                errors.append('Missing or empty evidence file: ' + str(file))
    for key in sorted(required - seen):
        errors.append('Omitted review row: ' + '/'.join(str(x) for x in key))
    score = ledger.get('score')
    if isinstance(score, bool) or not isinstance(score, (int, float)) or not (9 <= score <= 10):
        errors.append('Independent score must be at least 9 and at most 10; aim for 10.')
    return errors


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('ledger', type=Path)
    args = parser.parse_args()
    try:
        ledger = json.loads(args.ledger.read_text())
        errors = validate(ledger, args.ledger.resolve().parent)
    except (OSError, ValueError, TypeError, KeyError) as exc:
        errors = [f'Invalid review ledger: {exc}']
    print(json.dumps({'decision': 'FAIL' if errors else 'PASS', 'errors': errors,
                      'note': 'Coverage gate only; visual judgments belong to the independent critic.'}, indent=2))
    raise SystemExit(bool(errors))


if __name__ == '__main__':
    main()
