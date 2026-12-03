extends "res://tests/qa_save_migrations.gd"

func load_case(name: String, raw: PackedByteArray, expected: String, with_backup: bool, outcomes: Dictionary) -> void:
	var fixture := v18()
	var good := slot(JSON.stringify(fixture))
	if with_backup: put(Store.BACKUP,good)
	put(Store.PRIMARY,raw)
	var store := cold()
	var book := ledger()
	var code := store.load_into(book)
	check(store.recovery_outcome==expected,name+" outcome")
	match expected:
		"loaded-from-backup":
			check(code==OK and bytes(Store.PRIMARY)==good and bytes(Store.CORRUPT%1)==raw,name+" byte preservation")
			check(book.settlement.level==fixture.settlement.level,name+" restores previous ledger")
		"reset-with-backup":
			check(code==ERR_FILE_NOT_FOUND and not FileAccess.file_exists(directory.path_join(Store.PRIMARY)) and bytes(Store.CORRUPT%1)==raw,name+" preserved reset")
		"refused-newer":
			check(code==ERR_UNAVAILABLE and store.commit(book)==ERR_UNAVAILABLE,name+" prevents downgrade write")
			check(bytes(Store.PRIMARY)==raw and bytes(Store.BACKUP)==good and not FileAccess.file_exists(directory.path_join(Store.CORRUPT%1)) and not store.recovery_notice.is_empty(),name+" untouched")
		"loaded": check(code==OK and bytes(Store.PRIMARY)==raw,name+" loaded")
	outcomes[name]=store.recovery_outcome
	Profile.remove_owned(directory)
	directory=Profile.make_directory()

func _initialize() -> void:
	if not setup(): return
	var outcomes := {}
	var fixture := v18()
	var good := slot(JSON.stringify(fixture))
	var compressed_file := FileAccess.open_compressed(directory.path_join("qa-compressed"),FileAccess.WRITE,FileAccess.COMPRESSION_ZSTD)
	compressed_file.store_buffer(good)
	compressed_file.close()
	var compressed := bytes("qa-compressed")
	load_case("verified GCPF",compressed,"loaded",false,outcomes)
	var torn := compressed.duplicate()
	var block_count := int(torn.decode_u32(12)/torn.decode_u32(8))+1
	torn[16+4*block_count] ^= 128
	var cases := {
		"broken compressed frame":torn,
		"zero bytes":PackedByteArray(), "truncated":good.slice(0,good.size()/2),
		"invalid UTF-8":PackedByteArray([0xff,0xfe]), "wrong envelope type":"[]".to_utf8_buffer(),
		"payload is array":slot("[]"),"broken GCPF header":"GCPFbad".to_utf8_buffer(),
		"duplicate member":slot('{"version":17,"version":18}'),
		"invalid sha256":'{"format":1,"payload":"{}","sha256":"wrong"}'.to_utf8_buffer(),
		"NaN token":slot('{"version":18,"carried":{"wood":NaN}}'),
		"infinite token":slot('{"version":18,"carried":{"wood":Infinity}}'),
	}
	for pair in [["version string","18"],["fractional version",17.5]]:
		var changed := fixture.duplicate(true)
		changed.version=pair[1]
		cases[pair[0]]=slot(JSON.stringify(changed))
	for pair in [["negative stock",-1],["huge stock",1.0e200]]:
		var changed := fixture.duplicate(true)
		changed.stored.wood=pair[1]
		cases[pair[0]]=slot(JSON.stringify(changed))
	for key in ["stored","version"]:
		var changed := fixture.duplicate(true)
		changed.erase(key)
		cases["missing "+key]=slot(JSON.stringify(changed))
	var wrong := fixture.duplicate(true)
	wrong.stored["unknown-kind"]=1
	cases["unknown material"]=slot(JSON.stringify(wrong))
	var large := PackedByteArray()
	large.resize(Store.MAX_BYTES+1)
	cases["oversized file"]=large
	for name in cases: load_case(name,cases[name],"loaded-from-backup",true,outcomes)
	load_case("unrecoverable truncation",good.slice(0,20),"reset-with-backup",false,outcomes)
	var future := fixture.duplicate(true)
	future.version=Store.Inventory.SAVE_VERSION+1
	load_case("newer save",slot(JSON.stringify(future)),"refused-newer",true,outcomes)
	load_case("valid save",good,"loaded",false,outcomes)
	var store := cold()
	var lock := directory.path_join(Store.LOCK)
	DirAccess.make_dir_absolute(lock)
	FileAccess.open(lock.path_join("owner-2099999999"),FileAccess.WRITE).close()
	var book := ledger()
	check(store.commit(book)==OK and store.load_into(book)==OK,"dead pid recovery")
	outcomes["stale lock"]=store.recovery_outcome
	# A fourth unique failure cannot evict the only remaining evidence.
	var saved := []
	for i in range(1,4):
		var capture := ("prior damage %d"%i).to_utf8_buffer()
		put(Store.CORRUPT%i,capture)
		saved.append(capture)
	var fourth := "fourth damaged save".to_utf8_buffer()
	put(Store.PRIMARY,fourth)
	put(Store.BACKUP,good)
	var limited := cold()
	check(limited.load_into(book)==OK and limited.recovery_outcome=="loaded-from-backup" and limited.commit(book)==ERR_FILE_NO_PERMISSION and bytes(Store.PRIMARY)==fourth,"saturated archives permit read-only recovery")
	for i in range(1,4): check(bytes(Store.CORRUPT%i)==saved[i-1],"older capture preserved")
	outcomes["three occupied captures"]=limited.recovery_outcome+" (read-only)"
	finish({"matrix":outcomes})
