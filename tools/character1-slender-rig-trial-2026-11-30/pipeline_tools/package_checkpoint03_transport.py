#!/usr/bin/env python3
"""Package the exact frozen Checkpoint03 ZIP in three lossless transport ZIPs.

Only a raw consecutive byte chunk, identical JSON manifest and plain-language
instructions enter each ZIP_STORED part. This script remains in Git. It never
uploads, changes the original archive, or grants character quality approval.
"""
import argparse
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / 'deliverables/Slender-Character1-Repair-Checkpoint-03-Unapproved.zip'
SOURCE_BYTES = 822092786
SOURCE_SHA = '5b4dc82220743c9538326a715f108d97d214a5477c3d7036a78aa15f0cb2e281'
FOLDER = 'Slender-Character1-Repair-Checkpoint-03-Transport'
PARTS = 3
LIMIT = 300 * 1024 * 1024
BLOCK = 4 * 1024 * 1024


def file_sha(path):
    h = hashlib.sha256()
    with Path(path).open('rb') as stream:
        for data in iter(lambda: stream.read(BLOCK), b''):
            h.update(data)
    return h.hexdigest()


def json_bytes(value):
    return (json.dumps(value, indent=2, allow_nan=False) + '\n').encode()


def scan_chunks(source):
    before = source.stat()
    if before.st_size != SOURCE_BYTES:
        raise ValueError('Frozen source archive size differs')
    base, remainder = divmod(before.st_size, PARTS)
    sizes = [base + (i < remainder) for i in range(PARTS)]
    whole = hashlib.sha256(); rows = []; offset = 0
    with source.open('rb') as stream:
        for index, size in enumerate(sizes, 1):
            h = hashlib.sha256(); remaining = size
            while remaining:
                block = stream.read(min(BLOCK, remaining))
                if not block:
                    raise EOFError('Source archive truncated during chunk hash')
                h.update(block); whole.update(block); remaining -= len(block)
            rows.append({'part_number': index, 'offset_bytes': offset, 'size_bytes': size,
                'sha256': h.hexdigest(),
                'transport_archive_name': f'{FOLDER}-Part-{index:02d}-of-{PARTS:02d}.zip',
                'chunk_entry_name': f'{FOLDER}/chunk-{index:02d}-of-{PARTS:02d}.bin'})
            offset += size
        if stream.read(1):
            raise RuntimeError('Source archive grew during chunk hash')
    after = source.stat()
    signature = lambda s: (s.st_ino, s.st_size, s.st_mtime_ns)
    if signature(before) != signature(after) or whole.hexdigest() != SOURCE_SHA:
        raise RuntimeError('Frozen source archive identity changed')
    return rows


def stored_info(name, size):
    info = zipfile.ZipInfo(name, date_time=(2026, 11, 30, 0, 0, 0))
    info.compress_type = zipfile.ZIP_STORED
    info.file_size = size
    info.external_attr = 0o100644 << 16
    return info


def verify_part(path, row, manifest_data, instructions):
    expected_names = {row['chunk_entry_name'], FOLDER + '/TRANSPORT-MANIFEST.json',
                      FOLDER + '/RESTORE-INSTRUCTIONS.txt'}
    with zipfile.ZipFile(path) as archive:
        if set(archive.namelist()) != expected_names or len(archive.infolist()) != 3:
            raise RuntimeError('Unexpected or duplicate transport entries')
        if any(info.compress_type != zipfile.ZIP_STORED for info in archive.infolist()):
            raise RuntimeError('Every transport entry must be ZIP_STORED')
        if archive.testzip() is not None:
            raise RuntimeError('Transport part CRC failure')
        if archive.read(FOLDER + '/TRANSPORT-MANIFEST.json') != manifest_data:
            raise RuntimeError('Shared transport manifest differs')
        if archive.read(FOLDER + '/RESTORE-INSTRUCTIONS.txt') != instructions:
            raise RuntimeError('Shared restore instructions differ')
        h = hashlib.sha256(); size = 0
        with archive.open(row['chunk_entry_name']) as stream:
            for block in iter(lambda: stream.read(BLOCK), b''):
                h.update(block); size += len(block)
        if size != row['size_bytes'] or h.hexdigest() != row['sha256']:
            raise RuntimeError('Packaged raw chunk hash/size mismatch')
    if path.stat().st_size >= LIMIT:
        raise RuntimeError('Transport ZIP is not below the required 300 MiB limit')
    return {'path': str(path.resolve()), 'bytes': path.stat().st_size,
            'sha256': file_sha(path), 'chunk_sha256': row['sha256'],
            'crc_valid': True, 'chunk_hash_verified': True,
            'shared_manifest_exact': True, 'zip_stored_only': True}


def restore(folder, output):
    if output.exists():
        raise FileExistsError(output)
    manifest_data = (folder / 'TRANSPORT-MANIFEST.json').read_bytes()
    manifest = json.loads(manifest_data)
    if manifest['original_archive']['sha256'] != SOURCE_SHA:
        raise ValueError('Unexpected original checkpoint identity')
    rows = sorted(manifest['chunks'], key=lambda r: r['part_number'])
    if [r['part_number'] for r in rows] != [1, 2, 3]:
        raise ValueError('Exactly three uniquely ordered chunks are required')
    output.parent.mkdir(parents=True, exist_ok=True)
    whole = hashlib.sha256(); offset = 0
    with output.open('xb') as target:
        for row in rows:
            if row['offset_bytes'] != offset:
                raise ValueError('Chunk offsets contain a gap or overlap')
            with zipfile.ZipFile(folder / row['transport_archive_name']) as archive:
                if archive.read(FOLDER + '/TRANSPORT-MANIFEST.json') != manifest_data:
                    raise ValueError('Part uses a different shared manifest')
                h = hashlib.sha256(); size = 0
                with archive.open(row['chunk_entry_name']) as stream:
                    for block in iter(lambda: stream.read(BLOCK), b''):
                        target.write(block); whole.update(block); h.update(block); size += len(block)
                if h.hexdigest() != row['sha256'] or size != row['size_bytes']:
                    raise ValueError('Chunk verification failed while reassembling')
                offset += size
    if offset != SOURCE_BYTES or whole.hexdigest() != SOURCE_SHA or file_sha(output) != SOURCE_SHA:
        raise RuntimeError('Reassembled archive is not byte-exact')
    return {'reassembled_bytes': offset, 'reassembled_sha256': whole.hexdigest(),
            'exact_original_archive_reproduced': True}


def create(destination):
    if destination.exists():
        raise FileExistsError(destination)
    rows = scan_chunks(SOURCE)
    steps = [
        'Keep all three transport ZIP files; none is a complete checkpoint by itself.',
        'Extract each transport ZIP into the same new folder. The identically named manifest and instructions must be byte-identical across all three parts.',
        'Verify each extracted raw chunk against its byte count and SHA-256 in this manifest.',
        'Create a new binary file with the original_archive name below. Append the raw chunk bytes in part_number order 1, 2, 3, using the exact offset and size fields. Do not concatenate the outer transport ZIP files.',
        'The result must contain exactly 822092786 bytes and have SHA-256 5b4dc82220743c9538326a715f108d97d214a5477c3d7036a78aa15f0cb2e281 before it is treated as the original checkpoint.',
        'Open the verified reconstructed file as an ordinary ZIP. Its own MANIFEST.json and resume records describe the original data and unfinished character gates.',
        'Keep the original checkpoint and prior checkpoints unchanged. Transport verification does not approve the character rig.'
    ]
    manifest = {'schema': 'exact-archive-byte-transport-v1',
        'status': 'LOSSLESS_TRANSPORT_OF_UNAPPROVED_REPAIR_CHECKPOINT',
        'created_utc': datetime.now(timezone.utc).isoformat(),
        'original_archive': {'name': SOURCE.name, 'bytes': SOURCE_BYTES, 'sha256': SOURCE_SHA},
        'original_data_git_commit': 'a44caca254dfdfba46da0ee50c6349cdf8853b6c',
        'transport_part_count': PARTS, 'part_zip_size_limit_bytes_exclusive': LIMIT,
        'chunk_format': 'Raw consecutive bytes of the exact original ZIP, with no transformation',
        'chunks': rows, 'restore_instructions': steps,
        'script_or_executable_code_in_parts': False, 'character_quality_approval': 'NOT_PROVIDED'}
    manifest_data = json_bytes(manifest)
    instructions = ('Slender Character1 Checkpoint03 — lossless transport\n\n'
        'This is a transport wrapper for an UNAPPROVED repair checkpoint.\n\n'
        + '\n\n'.join(f'{i}. {step}' for i, step in enumerate(steps, 1))
        + '\n\nOriginal archive: ' + SOURCE.name + '\nOriginal bytes: ' + str(SOURCE_BYTES)
        + '\nOriginal SHA-256: ' + SOURCE_SHA + '\n').encode()
    destination.mkdir(parents=True)
    (destination / 'TRANSPORT-MANIFEST.json').write_bytes(manifest_data)
    (destination / 'RESTORE-INSTRUCTIONS.txt').write_bytes(instructions)
    parts = []
    with SOURCE.open('rb') as source:
        for row in rows:
            target = destination / row['transport_archive_name']
            partial = target.with_suffix('.partial.zip')
            with zipfile.ZipFile(partial, 'w', compression=zipfile.ZIP_STORED, allowZip64=True) as archive:
                archive.writestr(stored_info(FOLDER + '/TRANSPORT-MANIFEST.json', len(manifest_data)), manifest_data)
                archive.writestr(stored_info(FOLDER + '/RESTORE-INSTRUCTIONS.txt', len(instructions)), instructions)
                remaining = row['size_bytes']; h = hashlib.sha256()
                with archive.open(stored_info(row['chunk_entry_name'], remaining), 'w') as chunk:
                    while remaining:
                        block = source.read(min(BLOCK, remaining))
                        if not block:
                            raise EOFError('Source truncated while writing transport part')
                        chunk.write(block); h.update(block); remaining -= len(block)
                if h.hexdigest() != row['sha256']:
                    raise RuntimeError('Source chunk changed after manifest construction')
            verification = verify_part(partial, row, manifest_data, instructions)
            partial.rename(target); verification['path'] = str(target.resolve()); parts.append(verification)
            print(json.dumps({'completed_part': row['part_number'], 'bytes': verification['bytes'],
                              'sha256': verification['sha256']}), flush=True)
        if source.read(1):
            raise RuntimeError('Source grew during transport creation')
    with tempfile.TemporaryDirectory(prefix='checkpoint03-transport-reassembly-') as temporary:
        proof = restore(destination, Path(temporary) / SOURCE.name)
    if file_sha(SOURCE) != SOURCE_SHA or SOURCE.stat().st_size != SOURCE_BYTES:
        raise RuntimeError('Original archive changed during transport creation')
    report = {'status': 'THREE_TRANSPORT_PARTS_CRC_HASH_AND_REASSEMBLY_VERIFIED',
        'original_archive': manifest['original_archive'], 'original_archive_unchanged': True,
        'manifest_sha256': hashlib.sha256(manifest_data).hexdigest(),
        'transport_parts': parts, 'reassembly': proof, 'temporary_reassembled_copy_removed': True,
        'script_sha256': file_sha(__file__), 'independent_reviewer_audit': 'PENDING_SEPARATE_REVIEW',
        'character_quality_approval': 'NOT_PROVIDED', 'uploaded': False}
    (destination / 'transport-verification.json').write_bytes(json_bytes(report))
    print(json.dumps(report, indent=2), flush=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('mode', choices=['create', 'restore'])
    parser.add_argument('--directory', type=Path, default=ROOT / 'deliverables/checkpoint03-transport')
    parser.add_argument('--output', type=Path)
    args = parser.parse_args()
    if args.mode == 'create':
        create(args.directory.resolve())
    else:
        if args.output is None:
            parser.error('restore requires a new --output path')
        print(json.dumps(restore(args.directory.resolve(), args.output.resolve()), indent=2))
