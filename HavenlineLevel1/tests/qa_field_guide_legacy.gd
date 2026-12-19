extends "res://tests/qa_save_migrations.gd"

func _initialize() -> void:
	directory = Profile.make_directory()
	if directory.is_empty():
		quit(2)
		return
	var versions := []
	for row in JSON.parse_string(FileAccess.get_file_as_string(FIXTURES+"MANIFEST.json")):
		if row.expected=="gap": continue
		if directory.is_empty():
			quit(2)
			return
		var raw := FileAccess.get_file_as_bytes(FIXTURES+String(row.file))
		if row.shape=="payload": raw = slot(JSON.stringify(JSON.parse_string(raw.get_string_from_utf8())))
		put(Store.PRIMARY,raw)
		var store := cold()
		var inventory := ledger()
		var code := store.load_into(inventory)
		check(store.recovery_outcome==row.expected,"guide v%d outcome"%row.version)
		check(code==(OK if row.version>=17 else ERR_FILE_NOT_FOUND),"legacy policy")
		check(inventory.mission_book().state.discoveries.is_empty(),"no invented discoveries")
		if row.version>=17:
			inventory.mission_book().discover("wolf")
			check(store.commit(inventory)==OK,"commit discovery")
			var next := ledger()
			check(cold().load_into(next)==OK and next.mission_book().state.discoveries=={"wolf":true},"retain one discovery")
		versions.append(row.version)
		Profile.remove_owned(directory)
		directory = Profile.make_directory()
	finish({"versions":versions})
