extends SceneTree

const Store = preload("res://field_save.gd")
const Migrations = preload("res://save_migrations.gd")
const Profile = preload("res://tests/lifecycle_test_profile.gd")
const FIXTURES := "res://tests/fixtures/save_versions/"
var errors: Array[String] = []
var directory := ""

func check(ok: bool, label: String) -> void:
	if not ok:
		errors.append(label)
		push_error(label)

func setup() -> bool:
	var guard := Store.Profile.new()
	if not guard.configure(OS.get_cmdline_user_args()):
		push_error("Supply a marked disposable profile")
		quit(2)
		return false
	directory = Profile.make_directory()
	if not guard.configure([Store.Profile.FLAG + directory]):
		push_error("Could not create an owned disposable test directory")
		quit(2)
		return false
	return true

func cold() -> Store:
	var store := Store.new()
	check(store.configure([Store.Profile.FLAG + directory]),"marked profile")
	return store

func ledger() -> Store.Inventory:
	var book := Store.Inventory.new()
	check(book.configure(Store.Progress.offers()),"configure inventory")
	return book

func bytes(name: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(directory.path_join(name))

func put(name: String, raw: PackedByteArray) -> void:
	var f := FileAccess.open(directory.path_join(name),FileAccess.WRITE)
	check(f != null,"open disposable fixture")
	if f:
		f.store_buffer(raw)
		f.close()

func slot(payload: String) -> PackedByteArray:
	return JSON.stringify({"format":1,"sha256":payload.sha256_text(),"payload":payload}).to_utf8_buffer()

func v18() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(FIXTURES+"../w1_l02_automated_v18.json"))

func finish(summary: Dictionary) -> void:
	Profile.remove_owned(directory)
	summary["failures"] = errors
	print(JSON.stringify(summary))
	quit(0 if errors.is_empty() else 1)

func _initialize() -> void:
	if not setup(): return
	var fixture: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FIXTURES+"../w1_l02_automated_v17.json"))
	var original := fixture.duplicate(true)
	var registry := Migrations.steps()
	var fake := {"from":18,"to":19,"name":"test-only",
		"apply":func(s): s.version=19; s["test_only"]=true; return s,
		"validate":func(s): return [] if s.version==18 else ["wrong version"]}
	registry.append(fake)
	var next := Migrations.migrate(fixture,19,registry)
	check(next.get("test_only")==true and next.get("version")==19 and fixture==original,"ordered pure two-step migration")
	check(Migrations.migrate(next,19,registry)==next,"target idempotent")
	check(Migrations.migrate(fixture,19,[fake]).is_empty(),"gap refused")
	var cycle := fake.duplicate()
	cycle.to=17
	check(Migrations.migrate(fixture,19,[registry[0],cycle]).is_empty(),"cycle refused")
	check(Migrations.steps().size()==1,"production registry isolated")
	var checked := []
	for row in JSON.parse_string(FileAccess.get_file_as_string(FIXTURES+"MANIFEST.json")):
		if row.expected=="gap": continue
		var file := FIXTURES + String(row.file)
		check(FileAccess.get_sha256(file)==row.sha256,"fixture provenance v%d"%row.version)
		var raw := FileAccess.get_file_as_bytes(file)
		if row.shape=="payload": raw=slot(JSON.stringify(JSON.parse_string(raw.get_string_from_utf8())))
		put(Store.PRIMARY,raw)
		var store := cold()
		var book := ledger()
		var code := store.load_into(book)
		check(store.recovery_outcome==row.expected,"fixture v%d outcome"%row.version)
		if row.version<17:
			check(code==ERR_FILE_NOT_FOUND and bytes(Store.Progress.PLAYGROUND_RESET_BACKUP)==raw,"preserve old v%d bytes"%row.version)
		else:
			check(code==OK,"fixture loads")
			if row.version==17: check(bytes(Store.BACKUP)==raw,"original v17 bytes backed up")
			var published := bytes(Store.PRIMARY)
			check(store.commit(book)==OK and cold().load_into(book)==OK and bytes(Store.PRIMARY)==published,"stable v18 wire bytes")
		checked.append(row.version)
		Profile.remove_owned(directory)
		directory=Profile.make_directory()
	finish({"fixtures":checked,"migration_steps":2})
