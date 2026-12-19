extends "res://tests/qa_account_cloud_restore.gd"
## Exercise the replica with a real pre-migration payload. The inherited
## gateway and auth transport have no connection to a live service.
const FIXTURE := "w1_l02_automated_v17.json"

func wire(book) -> Dictionary:
	return JSON.parse_string(Replica.packet(book.snapshot()).payload)

func exercise(choice: String) -> void:
	var before := failures.size()
	var cloud := Cloud.new()
	cloud.remote.owner = OWNER
	var phone := device(cloud, choice)
	progress(phone.book, ["compat-wood"])
	check(phone.save.commit(phone.book) == OK, "save local camp")
	var local := saved_sha(phone)
	var original := Replica.packet(phone.book.snapshot())
	var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/" + FIXTURE))
	var packet := Replica.packet(old)
	cloud.remote.merge(packet, true)
	for revision in [1, 2]:
		cloud.remote.revision = revision
		check(sync_of(phone) == "conflict", "stage without overwriting")
		check(phone.replica.staged_revisions(OWNER) == [revision], "only the latest revision")
		check(saved_sha(phone) == local, "staging is read-only")

	var lock: String = phone.profile.path_join(Save.LOCK)
	var owner := lock.path_join("owner-" + str(OS.get_process_id()))
	if choice == "busy":
		check(DirAccess.make_dir_absolute(lock) == OK, "simulate another writer")
		var marker := FileAccess.open(owner, FileAccess.WRITE)
		marker.close()
	var outcome := resolve_of(phone, Replica.KEEP_DEVICE if choice == "device" else Replica.CLOUD)
	if choice == "busy":
		DirAccess.remove_absolute(owner)
		DirAccess.remove_absolute(lock)
		check(outcome == "restore_failed" and phone.replica.pending_choice(OWNER) == 2, "retain failed choice")
	else:
		check(phone.replica.pending_choice(OWNER) == 0, "clear resolved choice")
	var archive := "cloud-kept" if choice == "device" else "pre-restore"
	var safety: Dictionary = phone.store._read(phone.replica._record(OWNER, archive))
	check(safety.get("payload") == (packet.payload if choice == "device" else original.payload), "safety copy")
	var actual := loaded(phone)
	if choice == "cloud":
		var expected := new_book()
		old.version = 18
		check(outcome == "restored" and expected.restore(old), "accept v17")
		check(actual != null and wire(actual) == wire(expected), "migrated progress")
		check(FileAccess.get_sha256(phone.profile.path_join(Save.BACKUP)) == local, "prior local file")
	else:
		if choice == "device": check(outcome == "kept_device", "device chosen")
		check(saved_sha(phone) == local and actual != null and wire(actual) == JSON.parse_string(original.payload), "local preserved")
	check(cloud.writes == 0, "no implicit upload")
	print("COMPAT ", JSON.stringify({"case":"cloud " + choice, "fixture":FIXTURE,
		"outcome":outcome, "passed":failures.size() == before}))

func run() -> void:
	for choice in ["device", "cloud", "busy"]:
		exercise(choice)
	for phone in devices: _remove(phone.profile, true)
	for dir in dirs: _remove(dir, false)
	print("COMPAT_CLOUD checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(int(not failures.is_empty()))
