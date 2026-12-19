extends "res://tests/qa_save_migrations.gd"
## Each case uses a guarded profile. Cold reads share no inventory, store,
## verified journal revision or decoded payload with the preceding write.
const INPUTS := "res://tests/fixtures/"
const AUTOMATED := "w1_l02_automated_v18.json"
const CASH := "storehouse-cash-v17.json"

func fresh() -> void:
	Profile.remove_owned(directory)
	directory = Profile.make_directory()

func result(name: String, fixture: String, actual: String, success: bool, finding := false) -> void:
	print("COMPAT ", JSON.stringify({"case":name, "fixture":fixture,
		"outcome":actual, "passed":success, "finding":finding}))
	check(success, name + " " + fixture + " " + actual)

func campaign() -> Store.Inventory:
	var inv := Store.Inventory.new()
	check(inv.configure(Store.Progress.Levels.campaign_offers()), "campaign costs")
	return inv

func wire(state: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(state, "", true, true))

# Independent of Inventory.restore. Compare every original key, allowing new
# defaults and the known conversion of early vehicle payments to retired tender.
func kept(original: Dictionary, actual: Dictionary) -> bool:
	for key in original:
		if not actual.has(key): return false
		if original[key] is Dictionary:
			if not actual[key] is Dictionary or not kept(original[key], actual[key]): return false
		elif actual[key] != original[key]:
			return false
	return true

func progress_intact(original: Dictionary, actual: Dictionary) -> bool:
	original.version = 18
	var tender := {}
	for vehicle in ["snow_garage", "snow_truck"]:
		for kind in original.paid.get(vehicle, {}):
			var amount := int(original.paid[vehicle][kind])
			if amount > 0: tender[kind] = tender.get(kind, 0) + amount
		original.paid.erase(vehicle)
		original.build_order.erase(vehicle)
	if not tender.is_empty():
		original.settlement.truck_quote = ""
		original.settlement.retired_vehicle = {"tender":tender}
	if original.paid.get("survivor_recruit") == {"wood":0.0}:
		# Empty L2 slot predates the current survivor schedule.
		original.paid.erase("survivor_recruit")
	return kept(original, actual)

func ladder(file: String, raw: PackedByteArray, version: int, outcome := "loaded") -> void:
	fresh()
	put(Store.PRIMARY, raw)
	var store := cold()
	var inv := campaign()
	var code := store.load_into(inv)
	var ok := store.recovery_outcome == outcome
	var publication := ""
	if version < 17:
		ok = ok and code == ERR_FILE_NOT_FOUND and outcome == "reset-with-backup"
		ok = ok and bytes(Store.Progress.PLAYGROUND_RESET_BACKUP) == raw
		ok = ok and inv.snapshot() == campaign().snapshot() and store.commit(inv) == OK
	else:
		var original: Dictionary = JSON.parse_string(JSON.parse_string(raw.get_string_from_utf8()).payload)
		var expected := campaign()
		ok = ok and code == OK and expected.restore(original.duplicate(true))
		ok = ok and wire(inv.snapshot()) == wire(expected.snapshot())
		ok = ok and progress_intact(original, wire(inv.snapshot()))
		if version == 17: publication += " / migrated"
		if expected.retired_locked_vehicles: publication += " / retired locked vehicles"
		if expected.get("missions_changed") == true: publication += " / missions"
		ok = ok and bytes(Store.PRIMARY if publication.is_empty() else Store.BACKUP) == raw
		ok = ok and store._payload_version(directory.path_join(Store.PRIMARY)) == 18
	var disk := bytes(Store.PRIMARY) if FileAccess.file_exists(directory.path_join(Store.PRIMARY)) else PackedByteArray()
	var second := cold()
	var again := campaign()
	ok = ok and second.load_into(again) == OK and second.recovery_outcome == "loaded"
	ok = ok and wire(again.snapshot()) == wire(inv.snapshot())
	ok = ok and second.commit(again) == OK and disk == bytes(Store.PRIMARY)
	if version < 17: ok = ok and bytes(Store.Progress.PLAYGROUND_RESET_BACKUP) == raw
	result("v%d cold restart" % version, file, store.recovery_outcome + publication, ok)

func recovery() -> void:
	# Start from a fully published camp. A raw L2 automated fixture also
	# requires vehicle retirement and triggers an unrelated journal rotation.
	fresh()
	var seed := campaign()
	check(seed.restore(v18()) and cold().commit(seed) == OK, "canonical recovery seed")
	var good := bytes(Store.PRIMARY)
	for name in ["truncate", "checksum", "missing", "both damaged", "newer"]:
		fresh()
		var prior := good
		var primary := good.slice(0, 100)
		if name == "checksum":
			var envelope: Dictionary = JSON.parse_string(good.get_string_from_utf8())
			envelope.sha256 = "0".repeat(64)
			primary = JSON.stringify(envelope).to_utf8_buffer()
		if name == "both damaged": prior = good.slice(0, 80)
		if name == "newer":
			var future := v18()
			future.version = Store.Inventory.SAVE_VERSION + 1
			primary = slot(JSON.stringify(future))
		put(Store.BACKUP, prior)
		if name != "missing": put(Store.PRIMARY, primary)
		var store := cold()
		var inv := campaign()
		var code := store.load_into(inv)
		var outcome := store.recovery_outcome
		var ok: bool = false
		match name:
			"newer":
				ok = code == ERR_UNAVAILABLE and outcome == "refused-newer"
				ok = ok and not store.recovery_notice.is_empty() and store.commit(inv) == ERR_UNAVAILABLE
				ok = ok and bytes(Store.PRIMARY) == primary and bytes(Store.BACKUP) == prior
			"both damaged":
				ok = code == ERR_FILE_NOT_FOUND and outcome == "reset-with-backup"
				ok = ok and bytes(Store.CORRUPT % 1) == primary and bytes(Store.CORRUPT % 2) == prior
				ok = ok and inv.snapshot() == campaign().snapshot()
			"missing":
				# Known recovery gap: no automatic fallback. Check the remaining
				# copy is usable independently, never report this as restored.
				if code == ERR_FILE_NOT_FOUND:
					check(outcome.is_empty() and store.recovery_notice.is_empty(), "missing slot outcome")
					outcome = "missing primary, backup retained (manual recovery required)"
					ok = bytes(Store.BACKUP) == good and not FileAccess.file_exists(directory.path_join(Store.PRIMARY))
					put(Store.PRIMARY, bytes(Store.BACKUP))
					ok = ok and cold().load_into(inv) == OK
					if "--require-backup-recovery" in OS.get_cmdline_user_args(): ok = false
				else:
					ok = code == OK and outcome == "loaded-from-backup" and bytes(Store.PRIMARY) == good
			_:
				ok = code == OK and outcome == "loaded-from-backup"
				ok = ok and bytes(Store.PRIMARY) == good and bytes(Store.CORRUPT % 1) == primary
		if name in ["truncate", "checksum", "missing"]:
			ok = ok and wire(inv.snapshot()) == wire(seed.snapshot()) and bytes(Store.BACKUP) == good
		result(name, AUTOMATED, outcome, ok, name == "missing" and code == ERR_FILE_NOT_FOUND)

func interrupted() -> void:
	for active in [true, false]:
		fresh()
		var raw := FileAccess.get_file_as_bytes(INPUTS + CASH)
		put(Store.PRIMARY, raw)
		var starting := campaign()
		check(cold().load_into(starting) == OK, "migrate purchase")
		var primary := bytes(Store.PRIMARY)
		var lock := directory.path_join(Store.LOCK)
		DirAccess.make_dir_absolute(lock)
		var owner := Store.LOCK + "/owner-" + str(OS.get_process_id() if active else 2147483647)
		put(owner, PackedByteArray())
		var stage := Store.LOCK + "/inventory.stage"
		put(stage, raw)
		var inv := campaign()
		var store := cold()
		var ok := store.load_into(inv) == OK and bytes(Store.PRIMARY) == primary
		ok = ok and bytes(stage) == raw and wire(starting.snapshot()) == wire(inv.snapshot())
		if active:
			ok = ok and store.commit(inv) == ERR_BUSY and bytes(stage) == raw and bytes(Store.PRIMARY) == primary
		else:
			ok = ok and store.commit(inv) == OK and bytes(Store.PRIMARY) == primary
		result("purchase lock", CASH, "live" if active else "abandoned", ok)
		for path in [stage, owner]:
			if FileAccess.file_exists(directory.path_join(path)): DirAccess.remove_absolute(directory.path_join(path))
		if DirAccess.dir_exists_absolute(lock): DirAccess.remove_absolute(lock)

func _initialize() -> void:
	if not setup(): return
	var versions := {}
	for row in JSON.parse_string(FileAccess.get_file_as_string(FIXTURES + "MANIFEST.json")):
		if row.version < 7: continue
		versions[int(row.version)] = true
		var path: String = FIXTURES + row.file
		check(FileAccess.get_sha256(path) == row.sha256, "fixture hash")
		var raw := FileAccess.get_file_as_bytes(path)
		if row.shape == "payload": raw = slot(raw.get_string_from_utf8())
		ladder(row.file, raw, row.version, row.expected)
	check(versions.has_all(range(7, 19)), "all versions covered")
	ladder(CASH, FileAccess.get_file_as_bytes(INPUTS + CASH), 17)
	for file in DirAccess.get_files_at(INPUTS):
		if file.ends_with("_start_v18.json"):
			ladder(file, slot(FileAccess.get_file_as_string(INPUTS + file)), 18)
	for compressed in [false, true]:
		fresh()
		var inv := campaign()
		check(inv.restore(v18()), "initial state")
		var extra := {"owned":["coat"], "wallet":{"paid":999, "free":125},
			"receipts":{"order":true}, "extra":"x".repeat(Store.COMPRESS_AT if compressed else 1)}
		inv.world_state.future = extra.duplicate(true)
		var expected := wire(inv.snapshot())
		var reader := campaign()
		var ok := cold().commit(inv) == OK
		# GCPF is Godot's compressed FileAccess header.
		ok = ok and (bytes(Store.PRIMARY).decode_u32(0) == 0x46504347) == compressed
		ok = ok and cold().load_into(reader) == OK and wire(reader.snapshot()) == expected
		# Force a new revision. An unchanged commit can be a no-op.
		var writer := cold()
		ok = ok and writer.load_into(reader) == OK and wire(reader.world_state.get("future", {})) == wire(extra)
		reader.world_state.compat_write = true
		expected.world.compat_write = true
		var reopened := campaign()
		ok = ok and writer.commit(reader) == OK and cold().load_into(reopened) == OK
		ok = ok and wire(reopened.snapshot()) == expected and wire(reopened.world_state.get("future", {})) == wire(extra)
		result("unknown world section", "v18", "compressed" if compressed else "plain", ok)
	recovery()
	interrupted()
	finish({"suite":"compatibility"})
