#!/usr/bin/env python3
"""Freeze the selected unapproved data checkpoint; never upload or alter sources.

The inventory and a verified Git receipt are prerequisites. Every source must
still match its inventoried SHA before it is copied. The ZIP is not published
at its final path until its CRC and every entry SHA have been checked.
"""
import argparse
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path, PurePosixPath
import shutil
import tempfile
import zipfile

from prepare_repair_checkpoint03 import ROOT, stable_bytes, privacy_check, EXACT

NAME = 'Slender-Character1-Repair-Checkpoint-03-Unapproved'
REPLAY_CODE = [
    'pipeline_tools/compact_transition_checkpoint.py',
    'pipeline_tools/compact_glb_prefix_trials.py',
    'pipeline_tools/offline_transition_mixer.py',
    'pipeline_tools/measure_cap_boundary_normals.py',
    'pipeline_tools/verify_cap_uv_component.py',
    'pipeline_tools/verify_transition_checkpoint.py',
    'pipeline_tools/context_transition_surface_events.py',
    'pipeline_tools/annotate_dense_hand_contacts.py',
    'pipeline_tools/resolve_finite_footprint_precision.py',
    'pipeline_tools/final_candidate_scan.py',
    'pipeline_tools/prepare_repair_checkpoint03.py',
    'pipeline_tools/build_repair_checkpoint03.py',
]
FORBIDDEN_SUFFIXES = {'.py', '.cpp', '.h', '.js', '.ts', '.sh', '.so', '.pyc', '.zip'}


def sha(data):
    return hashlib.sha256(data).hexdigest()


def file_sha(path):
    h = hashlib.sha256()
    with Path(path).open('rb') as stream:
        for block in iter(lambda: stream.read(4 * 1024 * 1024), b''):
            h.update(block)
    return h.hexdigest()


def write_json(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, indent=2, allow_nan=False) + '\n')


def relative_path(value):
    p = PurePosixPath(value)
    if p.is_absolute() or '..' in p.parts or str(p) != value:
        raise ValueError('Unsafe archive path: ' + value)
    if p.suffix.lower() in FORBIDDEN_SUFFIXES:
        raise ValueError('Code, compiled output and nested archives are excluded: ' + value)
    return p


def read_selected(root, row):
    relative_path(row['path'])
    path = root / row['path']
    if path.is_symlink():
        raise ValueError('Symlink source is not accepted: ' + row['path'])
    data, stat = stable_bytes(path)
    if len(data) != row['bytes'] or sha(data) != row['sha256']:
        raise RuntimeError('Inventoried source changed; rebuild selection: ' + row['path'])
    privacy_check(path, data)
    return data, stat


def dependency_proof(plan):
    git = plan['git_checkpoint_currently_available']
    if plan['final_git_reference_pending'] or not git['remote_head_verified']:
        raise RuntimeError('A verified selected code head is required before snapshot')
    rows = {r['path']: r for r in plan['files']}
    metadata_path = git['metadata']
    if metadata_path not in rows:
        raise RuntimeError('Code hash metadata must accompany the Git receipt')
    metadata_data, _ = read_selected(ROOT, rows[metadata_path])
    code = {r['path']: r for r in json.loads(metadata_data)}
    expected = dict(plan['code_dependency_hashes_not_in_data_archive'])
    transition = json.loads((ROOT / 'evidence/checkpoint03_transition_replay/manifest.json').read_text())
    attribute = json.loads((ROOT / 'evidence/checkpoint03_attribute_replay/manifest.json').read_text())
    expected.update({
        'pipeline_tools/compact_transition_checkpoint.py': transition['script_sha256'],
        'pipeline_tools/offline_transition_mixer.py': transition['mixer_sha256'],
        'pipeline_tools/compact_glb_prefix_trials.py': attribute['script_sha256'],
    })
    verified_code = []
    for path in sorted(set(REPLAY_CODE) | set(expected)):
        if path not in code:
            raise RuntimeError('Required code is absent from the selected Git metadata: ' + path)
        digest = file_sha(ROOT / path)
        if digest != code[path]['sha256'] or (path in expected and digest != expected[path]):
            raise RuntimeError('Required replay/package code hash mismatch: ' + path)
        verified_code.append({'path': path, 'sha256': digest})
    for path, digest in EXACT.items():
        if path not in rows or rows[path]['sha256'] != digest:
            raise RuntimeError('Required exact source/input missing from selection: ' + path)
    compact_files = []
    for case in transition['cases']:
        for kind in ('raw', 'grounded'):
            item = case[kind]
            path = 'evidence/checkpoint03_transition_replay/' + item['compact_relative_path']
            if rows.get(path, {}).get('sha256') != item['compact_sha256']:
                raise RuntimeError('Transition replay input is missing or changed: ' + path)
            compact_files.append(path)
    for item in attribute['trials']:
        path = 'evidence/checkpoint03_attribute_replay/' + item['delta_file']
        if rows.get(path, {}).get('sha256') != item['delta_sha256']:
            raise RuntimeError('Attribute replay input is missing or changed: ' + path)
        compact_files.append(path)
    if rows.get(transition['candidate_relative_path'], {}).get('sha256') != transition['candidate_sha256']:
        raise RuntimeError('The exact transition reconstruction GLB must be archived')
    if rows.get(attribute['base_relative_path'], {}).get('sha256') != attribute['base_sha256']:
        raise RuntimeError('The exact attribute reconstruction GLB must be archived')
    return {'scope': 'Declared authoritative inputs and reconstruction dependencies; no quality approval',
            'git_checkpoint': git, 'verified_code_hashes': verified_code,
            'compact_inputs_verified_in_inventory': compact_files,
            'original_transition_npz_count': 8, 'original_attribute_glb_count': 4,
            'whole_character_approved': False}


def verify_zip(path, entries, prefix):
    expected = {prefix + '/' + e['path']: e for e in entries}
    with zipfile.ZipFile(path) as archive:
        names = archive.namelist()
        if len(names) != len(set(names)) or set(names) != set(expected):
            raise RuntimeError('ZIP entries/duplicates differ from the declared manifest')
        bad = archive.testzip()
        if bad:
            raise RuntimeError('ZIP CRC failure: ' + bad)
        for name, entry in expected.items():
            h = hashlib.sha256(); size = 0
            with archive.open(name) as stream:
                for block in iter(lambda: stream.read(4 * 1024 * 1024), b''):
                    h.update(block); size += len(block)
            if size != entry['bytes'] or h.hexdigest() != entry['sha256']:
                raise RuntimeError('ZIP entry SHA/length mismatch: ' + name)


def self_test():
    """Exercise actual container verification and fail-closed hash handling."""
    with tempfile.TemporaryDirectory(prefix='checkpoint03-packer-fixture-') as folder:
        root = Path(folder); data = b'checkpoint fixture\x00\xff\n' * 37
        entry = {'path': 'small.bin', 'bytes': len(data), 'sha256': sha(data)}
        path = root / 'fixture.zip'
        with zipfile.ZipFile(path, 'w', compression=zipfile.ZIP_DEFLATED) as archive:
            archive.writestr('fixture/small.bin', data)
        verify_zip(path, [entry], 'fixture')
        rejected = False
        try:
            verify_zip(path, [dict(entry, sha256='0' * 64)], 'fixture')
        except RuntimeError:
            rejected = True
        if not rejected:
            raise AssertionError('Mismatched expected entry hash was accepted')
        for unsafe in ('../outside.json', '/absolute.json', 'nested/code.py', 'old.zip'):
            try:
                relative_path(unsafe)
            except ValueError:
                continue
            raise AssertionError('Unsafe/excluded path was accepted: ' + unsafe)
    print(json.dumps({'status': 'PACKER_MECHANICS_FIXTURE_PASSED',
                      'valid_zip_crc_and_sha': True, 'wrong_hash_rejected': True,
                      'path_and_code_exclusions_enforced': True,
                      'quality_approval': 'NOT_PROVIDED'}))


def build(plan_path):
    plan_data = plan_path.read_bytes(); plan = json.loads(plan_data)
    if plan['status'] != 'INVENTORY_ONLY_NOT_SNAPSHOTTED_NOT_ZIPPED_NOT_APPROVED':
        raise RuntimeError('Expected a completed inventory-only plan')
    files = plan['files']
    if len(files) != len({r['path'] for r in files}):
        raise RuntimeError('Duplicate input paths')
    proof = dependency_proof(plan)
    prior = plan['unchanged_prior_archive']
    if file_sha(ROOT / prior['path']) != prior['sha256']:
        raise RuntimeError('Prior checkpoint identity changed')
    dest = ROOT / 'deliverables'; stage = dest / 'repair-checkpoint-03-staging'
    final = dest / (NAME + '.zip'); partial = dest / (NAME + '.partial.zip')
    for path in (stage, final, partial):
        if path.exists():
            raise FileExistsError(path)
    stage.mkdir(parents=True)
    started = datetime.now(timezone.utc).isoformat(); entries = []
    for index, row in enumerate(files):
        data, stat = read_selected(ROOT, row)
        output = stage / row['path']; output.parent.mkdir(parents=True, exist_ok=True)
        output.write_bytes(data)
        entries.append({k: row[k] for k in ('path', 'bytes', 'sha256', 'group')} |
                       {'source_mtime_ns': stat.st_mtime_ns, 'snapshot_validation': 'stable bytes, syntax/privacy and inventoried SHA'})
        if (index + 1) % 2000 == 0:
            print(json.dumps({'snapshotted_files': index + 1, 'required': len(files)}), flush=True)
    if plan_path.read_bytes() != plan_data:
        raise RuntimeError('Inventory changed during snapshot')
    draft = dest / 'repair-checkpoint-03-draft'
    readme = (draft / 'RESUME-README.md').read_text()
    readme = readme.replace('# Slender Character1 — Repair Checkpoint03 draft', '# Slender Character1 — Repair Checkpoint03')
    readme = readme.replace('**UNAPPROVED. Inventory only: no new ZIP, data snapshot or upload exists yet.**',
        '**UNAPPROVED REPAIR DATA CHECKPOINT. This snapshot preserves the exact selected assets, evidence and unresolved gates. It is not a finished character release.**')
    readme = readme.replace('This draft inventories ', 'This snapshot inventories ')
    readme += '\n## Archive integrity\n\n`MANIFEST.json` records every archived entry with its byte count and SHA-256. The external verification record reports the complete ZIP hash, CRC result and all-entry hash verification. A separate archive-only review may approve storage integrity without approving the character. Checkpoint02 and every source/model input remain unchanged.\n'
    (stage / 'RESUME-README.md').write_text(readme)
    status = json.loads((draft / 'CHECKPOINT-STATUS.json').read_text())
    status.update(status='UNAPPROVED_REPAIR_DATA_CHECKPOINT', archive_built=True,
                  archive_independent_review='PENDING_SEPARATE_REVIEW', uploaded=False,
                  git_commit=proof['git_checkpoint']['commit'], git_tree=proof['git_checkpoint']['tree'])
    write_json(stage / 'CHECKPOINT-STATUS.json', status)
    shutil.copyfile(draft / 'REQUIREMENTS-AND-GATES.json', stage / 'REQUIREMENTS-AND-GATES.json')
    write_json(stage / 'CODE-REFERENCE-AND-DEPENDENCIES.json', proof)
    write_json(stage / 'SELECTION-SCOPE.json', {
        'inventory_sha256': sha(plan_data), 'inventory_generated_utc': plan['generated_utc'],
        'source_files': len(files), 'source_uncompressed_bytes': sum(x['bytes'] for x in files),
        'exclusions': plan['exclusions'], 'unfinished_character_gates': plan['unfinished_character_gates'],
        'quality_approval': 'NOT_PROVIDED'})
    for name in ('RESUME-README.md', 'CHECKPOINT-STATUS.json', 'REQUIREMENTS-AND-GATES.json',
                 'CODE-REFERENCE-AND-DEPENDENCIES.json', 'SELECTION-SCOPE.json'):
        data = (stage / name).read_bytes()
        privacy_check(stage / name, data)
        entries.append({'path': name, 'bytes': len(data), 'sha256': sha(data), 'group': 'standalone-resume-record'})
    completed = datetime.now(timezone.utc).isoformat()
    manifest = {'schema_version': 1, 'status': 'UNAPPROVED_REPAIR_DATA_CHECKPOINT',
        'archive_name': final.name, 'repository': proof['git_checkpoint']['repository'],
        'branch': proof['git_checkpoint']['branch'], 'code_prefix': proof['git_checkpoint']['folder'],
        'git_commit': proof['git_checkpoint']['commit'], 'git_tree': proof['git_checkpoint']['tree'],
        'snapshot_started_utc': started, 'snapshot_completed_utc': completed,
        'file_count_excluding_this_manifest': len(entries),
        'uncompressed_bytes_excluding_this_manifest': sum(e['bytes'] for e in entries),
        'entries': entries, 'exclusions': plan['exclusions'], 'whole_character_approved': False,
        'manifest_self_hash': 'Recorded externally to avoid self-referential hashing.'}
    write_json(stage / 'MANIFEST.json', manifest)
    manifest_data = (stage / 'MANIFEST.json').read_bytes()
    all_entries = entries + [{'path': 'MANIFEST.json', 'bytes': len(manifest_data),
                             'sha256': sha(manifest_data), 'group': 'manifest'}]
    # Stream each frozen staging entry into the new archive. A changed stage is
    # caught both before writing and by the independent ZIP hash traversal.
    with zipfile.ZipFile(partial, 'w', compression=zipfile.ZIP_DEFLATED, compresslevel=6, allowZip64=True) as archive:
        for index, entry in enumerate(all_entries):
            path = stage / entry['path']
            if path.stat().st_size != entry['bytes'] or file_sha(path) != entry['sha256']:
                raise RuntimeError('Staging bytes changed: ' + entry['path'])
            archive.write(path, arcname=NAME + '/' + entry['path'])
            if (index + 1) % 4000 == 0:
                print(json.dumps({'archived_files': index + 1, 'required': len(all_entries)}), flush=True)
    verify_zip(partial, all_entries, NAME)
    if file_sha(ROOT / prior['path']) != prior['sha256']:
        raise RuntimeError('Prior checkpoint changed during archive creation')
    partial.rename(final)
    result = {'status': 'ZIP_CRC_AND_EVERY_ENTRY_SHA256_VERIFIED', 'archive': str(final),
        'archive_bytes': final.stat().st_size, 'archive_sha256': file_sha(final),
        'zip_entries': len(all_entries), 'verified_entry_hashes': len(all_entries),
        'manifest_sha256': sha(manifest_data), 'manifest_entries': len(entries),
        'uncompressed_bytes': sum(e['bytes'] for e in all_entries),
        'git_commit': proof['git_checkpoint']['commit'], 'git_tree': proof['git_checkpoint']['tree'],
        'inventory_sha256': sha(plan_data), 'previous_checkpoint_unchanged': True,
        'declared_dependencies_verified': True, 'approved_for_character_release': False,
        'archive_independent_review': 'PENDING_SEPARATE_REVIEW', 'uploaded': False}
    write_json(dest / 'repair-checkpoint-03-verification.json', result)
    shutil.copyfile(stage / 'MANIFEST.json', dest / 'repair-checkpoint-03-manifest.json')
    shutil.copyfile(stage / 'RESUME-README.md', dest / 'Repair-Checkpoint-03-README.md')
    print(json.dumps(result, indent=2), flush=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--self-test', action='store_true')
    parser.add_argument('--plan', type=Path, default=ROOT / 'deliverables/repair-checkpoint-03-inventory-plan.json')
    args = parser.parse_args()
    if args.self_test:
        self_test()
    else:
        build(args.plan.resolve())
