"""Read-only archive integrity/status check, independent of the packer's verifier."""
from pathlib import Path, PurePosixPath
from collections import Counter
import hashlib, json, stat, zipfile

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'critic_evidence/rig_v07/checkpoint03_archive_independent'
OUT.mkdir(exist_ok=True)
archive = ROOT / 'deliverables/Slender-Character1-Repair-Checkpoint-03-Unapproved.zip'
expected_hash = '5b4dc82220743c9538326a715f108d97d214a5477c3d7036a78aa15f0cb2e281'
expected_size = 822092786

def sha_file(p):
    h=hashlib.sha256()
    with Path(p).open('rb') as f:
        for chunk in iter(lambda:f.read(8<<20),b''): h.update(chunk)
    return h.hexdigest()

assert archive.stat().st_size == expected_size
assert sha_file(archive) == expected_hash
known_models = {
 'source/01a011c7-d13a-74a3-aff4-45e8890012d9.glb':'a856ed67ed2244cce93b683efd9096f5d6323d45718c6a0df68b5c166ec83634',
 'local_rig/hand_repair_candidate_v02.glb':'fb5ad2c0146b768908c5829c7520c8eba19f11bdf00afe0f31b463f0fef85929',
 'local_rig/character1-slender-rig-v05.glb':'52898b634f51a273c98962fef30e7dfc6099b4b64e40ce1ab7eb697cd67bc838',
 'local_rig/character1-slender-body-trial-v06.glb':'c7b0a9d3aeeb397cbc3ca3cc259523a9e762bde6a59491da4b75e71fcea910a8',
 'local_rig/character1-slender-rig-v07.glb':'7b3f2a76b1a203133c0ef8a2d7bc978851c294c363c5781c4f6b5a6a3c72a61f',
}
with zipfile.ZipFile(archive) as z:
    infos=z.infolist(); full_names=[i.filename for i in infos]
    prefix='Slender-Character1-Repair-Checkpoint-03-Unapproved/'
    assert all(n.startswith(prefix) for n in full_names)
    names=[n[len(prefix):] for n in full_names]
    def read(name): return z.read(prefix+name)
    assert len(names)==len(set(names))==26301
    assert all(not n.startswith('/') and '..' not in PurePosixPath(n).parts and '\\' not in n for n in names)
    assert all(not stat.S_ISLNK(i.external_attr>>16) and not i.is_dir() for i in infos)
    manifest_bytes=read('MANIFEST.json')
    manifest_sha=hashlib.sha256(manifest_bytes).hexdigest()
    assert manifest_sha=='024cb6262ed45afaff6a293ccaeeef84ae966d6030f972ad1065be0af63ff9b1'
    assert manifest_bytes==(ROOT/'deliverables/repair-checkpoint-03-manifest.json').read_bytes()
    manifest=json.loads(manifest_bytes)
    records={e['path']:e for e in manifest['entries']}
    assert len(records)==26300
    assert set(names)==set(records)|{'MANIFEST.json'}
    hashes={}; total=0
    for count,info in enumerate(infos,1):
        name=info.filename[len(prefix):]
        h=hashlib.sha256(); size=0
        with z.open(info) as f:
            for chunk in iter(lambda:f.read(1<<20),b''):
                h.update(chunk);size+=len(chunk)
        digest=h.hexdigest(); hashes[name]=digest;total+=size
        assert size==info.file_size
        if name!='MANIFEST.json':
            assert size==records[name]['bytes'],name
            assert digest==records[name]['sha256'],name
        if count%5000==0: print(json.dumps({'entries_verified':count,'required':26301}),flush=True)
    # Reading every member to EOF verifies its CRC independently through ZipFile.
    assert total==995429548
    assert {n for n in names if n.endswith('.glb')}==set(known_models)
    assert all(hashes[p]==h for p,h in known_models.items())
    forbidden_suffixes={'.py','.pyc','.so','.dll','.js','.ts','.sh','.zip','.blend'}
    forbidden=[n for n in names if PurePosixPath(n).suffix.lower() in forbidden_suffixes]
    assert not forbidden,forbidden[:10]
    assert not any('01a011c6-d9b7-7e97-b4d2-0ff0efe7a5eb' in n or 'Character1Fresh.glb' in n for n in names)
    status=json.loads(read('CHECKPOINT-STATUS.json'))
    req=json.loads(read('REQUIREMENTS-AND-GATES.json'))
    readme=read('RESUME-README.md').decode()
    assert status['status']=='UNAPPROVED_REPAIR_DATA_CHECKPOINT' and status['final_rig_approved'] is False
    assert status['original_source_sha256']==known_models[next(iter(known_models))]
    assert status['latest_candidate_sha256']==known_models['local_rig/character1-slender-rig-v07.glb']
    assert status['git_commit']==manifest['git_commit']=='a44caca254dfdfba46da0ee50c6349cdf8853b6c'
    assert req['threshold']=={'whole_character_strictly_above':9.0,'project_motion_minimum':9.5,'target':10,'all_mandatory_checks_must_pass':True,'missing_evidence_blocks_approval':True}
    assert set(req['required_clip_set'])=={'Walk','WalkForward','Run','RunForward','FingerProbe','HandRanges','DeepKneeProbe'}
    assert 'cap appearance remains failed' in readme.lower()
    assert 'outside this snapshot' in readme and 'not claim a completed hosted Meshy auto-rig' in readme
    replay=json.loads(read('evidence/checkpoint03_transition_replay/manifest.json'))
    replay_audit=json.loads(read('evidence/checkpoint03_transition_replay/independent_verification/report.json'))
    replay_compact=[]
    for case in replay['cases']:
        for kind in ('raw','grounded'):
            rec=case[kind]
            p='evidence/checkpoint03_transition_replay/'+rec['compact_relative_path']
            assert hashes[p]==rec['compact_sha256']
            replay_compact.append(p)
    assert len(replay_compact)==8
    attrs=json.loads(read('evidence/checkpoint03_attribute_replay/manifest.json'))
    assert attrs['base_sha256']==known_models[attrs['base_relative_path']]
    assert len(attrs['trials'])==4
    for trial in attrs['trials']:
        p='evidence/checkpoint03_attribute_replay/'+trial['delta_file']
        assert hashes[p]==trial['delta_sha256']
    result={
       'review_scope':'Archive integrity, exact critical identities, declared reconstruction inputs and honest checkpoint status only; no rig quality approval.',
       'status':'PASS_ARCHIVE_ONLY','score':10.0,'whole_character_approved':False,
       'archive_path':str(archive.relative_to(ROOT)),'archive_sha256':expected_hash,'archive_bytes':expected_size,
       'manifest_sha256':manifest_sha,'zip_entries':len(names),'crc_verified_entries':len(names),'sha256_verified_entries':len(names),'uncompressed_bytes':total,
       'unsafe_or_duplicate_paths':0,'critical_full_models':known_models,
       'stored_transition_compact_inputs':replay_compact,'failed_attribute_trial_deltas':len(attrs['trials']),
       'status_and_source_checks':'PASS: source A exact; all seven clips; local fallback identified; cap appearance failed; whole character unapproved; thresholds preserved.',
       'exclusions_checked':'No source-B/compact-model file, code/compiled cache, nested ZIP, or unselected posed-cap experiment.',
       'replay_scope':'Stored compact/delta inputs and their recorded independent replay reports verified inside the archive; full transition replay was not repeated by this archive integrity check.',
       'post_snapshot_addendum':'The independent declared-transition review completed after this immutable snapshot. Its frozen pending wording was accurate when packaged; attach the later review separately.',
       'script_sha256':sha_file(__file__),
    }
    (OUT/'archive-verification.json').write_text(json.dumps(result,indent=2)+'\n')
print(json.dumps({'status':result['status'],'score':result['score'],'entries':len(names),'record_sha256':sha_file(OUT/'archive-verification.json')}),flush=True)
