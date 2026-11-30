"""Independently reconstruct a temporary original ZIP from the packaged chunks."""
from pathlib import Path, PurePosixPath
import hashlib, json, os, tempfile, zipfile

ROOT=Path(__file__).resolve().parents[2]
PARTS=ROOT/'deliverables/checkpoint03-transport'
OUT=ROOT/'critic_evidence/rig_v07/checkpoint03_archive_independent'
manifest_bytes=(PARTS/'TRANSPORT-MANIFEST.json').read_bytes()
manifest=json.loads(manifest_bytes)
manifest_hash=hashlib.sha256(manifest_bytes).hexdigest()
assert manifest_hash=='04d53750df8dae7d5f5a8416a3ab78ecb1b11f2f5c9e96664918cc75dba017e7'
expected_parts=[
 ('e07f5ee4e2c3466dcefc71eec2e2d7b7efb1cf3a61be74b234fa78f0f1704410',274035857),
 ('b0dc2d46074d37b4a801fdac308bbd47296fb1cf75bd812aee8e33bae7f283c2',274035857),
 ('d243c21b88cd4d664271761dbaa3a9ceccaee06b1cbcea8ffdfa854d91224f44',274035856),
]
def digest(p):
    h=hashlib.sha256()
    with Path(p).open('rb') as f:
        for b in iter(lambda:f.read(8<<20),b''):h.update(b)
    return h.hexdigest()

fd,tmp=tempfile.mkstemp(prefix='critic-checkpoint03-reassembled-',suffix='.zip',dir=OUT)
os.close(fd); tmp=Path(tmp)
records=[]; instructions=None
try:
    with tmp.open('wb') as out:
        for chunk,(expected_hash,expected_size) in zip(manifest['chunks'],expected_parts,strict=True):
            p=PARTS/chunk['transport_archive_name']
            assert p.stat().st_size==expected_size<300*1024*1024
            assert digest(p)==expected_hash
            assert chunk['part_number']==len(records)+1
            assert out.tell()==chunk['offset_bytes']
            with zipfile.ZipFile(p) as z:
                names=z.namelist()
                assert len(names)==len(set(names))==3
                assert all(not n.startswith('/') and '..' not in PurePosixPath(n).parts for n in names)
                meta=[n for n in names if n.endswith('/TRANSPORT-MANIFEST.json')]
                txt=[n for n in names if n.endswith('.txt')]
                assert len(meta)==len(txt)==1
                assert set(names)=={meta[0],txt[0],chunk['chunk_entry_name']}
                assert z.read(meta[0])==manifest_bytes
                current_instructions=z.read(txt[0])
                if instructions is None:instructions=current_instructions
                assert current_instructions==instructions
                info=z.getinfo(chunk['chunk_entry_name'])
                assert info.compress_type==zipfile.ZIP_STORED and info.file_size==chunk['size_bytes']
                h=hashlib.sha256(); n=0
                with z.open(info) as raw:
                    for b in iter(lambda:raw.read(8<<20),b''):
                        h.update(b);out.write(b);n+=len(b)
                assert h.hexdigest()==chunk['sha256'] and n==chunk['size_bytes']
                records.append({'part':chunk['part_number'],'archive_name':p.name,'archive_sha256':expected_hash,
                    'archive_bytes':expected_size,'raw_chunk_sha256':h.hexdigest(),'raw_chunk_bytes':n,
                    'offset_bytes':chunk['offset_bytes'],'all_three_member_crcs_checked':True})
                print(json.dumps({'part_verified':chunk['part_number'],'reassembled_bytes':out.tell()}),flush=True)
    assert tmp.stat().st_size==822092786==manifest['original_archive']['bytes']
    original_hash=digest(tmp)
    assert original_hash=='5b4dc82220743c9538326a715f108d97d214a5477c3d7036a78aa15f0cb2e281'==manifest['original_archive']['sha256']
    with zipfile.ZipFile(tmp) as z:
        assert len(z.infolist())==26301
        original_manifest=z.read('Slender-Character1-Repair-Checkpoint-03-Unapproved/MANIFEST.json')
        assert hashlib.sha256(original_manifest).hexdigest()=='024cb6262ed45afaff6a293ccaeeef84ae966d6030f972ad1065be0af63ff9b1'
    result={'scope':'Lossless archive transport only. No character-quality approval.','status':'PASS_EXACT_REASSEMBLY_FROM_THREE_PACKAGED_CHUNKS','score':10.0,
       'manifest_sha256':manifest_hash,'parts':records,'reassembled_bytes':tmp.stat().st_size,'reassembled_sha256':original_hash,
       'reassembled_zip_entries':26301,'same_manifest_and_instructions_in_all_parts':True,
       'crc_scope':'Every member of every transport part was read to EOF. Original archive CRC verification transfers by complete byte identity to the separately verified original ZIP.',
       'input_files_unchanged':True,'temporary_reconstruction_removed':True,'whole_character_approved':False,
       'script_sha256':digest(__file__)}
finally:
    if tmp.exists():tmp.unlink()
assert not tmp.exists()
(OUT/'transport-verification.json').write_text(json.dumps(result,indent=2)+'\n')
print(json.dumps({'status':result['status'],'record_sha256':digest(OUT/'transport-verification.json')}),flush=True)
