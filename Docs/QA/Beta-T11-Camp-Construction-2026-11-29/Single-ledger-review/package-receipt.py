import hashlib,json,pathlib
root=pathlib.Path(__file__).parent
def report(file):
    lines=(root/file).read_text().splitlines()
    assert not any(l.startswith(('ERROR:','WARNING:','SCRIPT ERROR:')) for l in lines)
    r=[json.loads(l.split(' ',1)[1]) for l in lines if l.startswith('T11_SINGLE_NATIVE ')]
    assert len(r)==1 and r[0]['passed'] and all(r[0]['checks'].values())
    return r[0],lines[0]
writer, engine=report('writer.log')
cold, replay_engine=report('cold.log')
assert writer['writer_pid']!=cold['cold_pid'] and replay_engine==engine
assert writer['completed_primary']==cold['completed_primary']
assert writer['optional_reveal_played']==cold['optional_reveal_played']==False and cold['mesh_loaded'] and not writer['asset_loaded']
files=['project/qa_t11_single/native_single_qa.gd','project/qa_t11_single/prototype_adapter.gd','project/qa_t11_single/synthetic_contract.gd','run-single-native.sh','private-field-inventory-review.patch','stage-private-patch.py']
out={'base':writer['base'],'level1_tree':'b234111663a3cc09a2abf423e04e6389d84be3a9','godot_engine':engine,'passed':True,
'fixture_sha256':'dba6a4d33356d15ff52997fb200730d0bd07cdf872ab7c993a72cc713745d88e','check_count':writer['count']+cold['count'],
'verified_untouched_non_test_checkout_blobs':797,'native_journal_blob':'96b886729aa50723a0bebfe85ce71ae85b4539d8','writer':writer,'cold':cold,
'files_sha256':{name:hashlib.sha256((root/name).read_bytes()).hexdigest() for name in files},
'scope':'single native inventory ledger, private experimental receipt/restore schema and synthetic named fixture, exact native save commit, actual cold static mesh hydration headless; no shipping path or prices'}
(root/'T11-single-native-stored-receipt.json').write_text(json.dumps(out,indent=2,sort_keys=True)+'\n')
print(out['check_count'],out['writer']['count'],out['cold']['count'])
