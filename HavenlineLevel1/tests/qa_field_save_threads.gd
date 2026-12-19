extends SceneTree

const Store = preload("res://field_save.gd")
const Profile = preload("res://opening_save.gd")
const Session = preload("res://tests/lifecycle_test_profile.gd")
const OFFERS := {"hearth": {"wood": 2, "stone": 1}}
const ITERATIONS := 300
const SEED := 1272026

var failures: Array[String] = []
var profile := ""
var now := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures.append(label)
		push_error(label)

func ledger() -> Store.Inventory:
	var book := Store.Inventory.new()
	book.configure(OFFERS)
	return book

func args() -> PackedStringArray:
	return PackedStringArray([Profile.FLAG + profile])

func capture(book: Store.Inventory) -> Dictionary:
	return {"costs": book.configured_costs.duplicate(true), "state": book.snapshot()}

func envelope(book: Store.Inventory) -> String:
	var payload := JSON.stringify(book.snapshot())
	return JSON.stringify({"format": 1, "sha256": payload.sha256_text(), "payload": payload})

func snapshot_ownership() -> void:
	var book := Store.Inventory.new()
	check(book.configure(Store.Progress.Levels.campaign_offers()), "campaign snapshot ledger configured")
	book.collect("snapshot-wood", "wood")
	book.world_state["test"] = {"entries": [1]}
	var captured := capture(book)
	var exact := JSON.stringify(captured.state)
	book.collect("snapshot-later", "wood")
	book.paid.center_hearth.wood += 1
	book.legacy_prices.append("storage_wood")
	book.world_state.test.entries.append(2)
	book.settlement.worker_load.wood += 1
	check(JSON.stringify(captured.state) == exact, "a single capture owns the journal, receipts and nested world arrays")

func first_publish() -> void:
	var store := Store.new()
	check(store.configure(args()), "initial publication profile")
	var book := ledger()
	book.collect("first", "wood")
	var other := ledger()
	other.collect("foreign-first", "stone")
	var directory := profile
	var primary := directory.path_join(Store.PRIMARY)
	var replacement := directory.path_join("replacement")
	var file := FileAccess.open(replacement, FileAccess.WRITE)
	file.store_string(envelope(other))
	file.close()
	var entered := Semaphore.new()
	# Model an external atomic replacement immediately after the first rename,
	# during the interval in which the in-memory revision is still empty.
	store.publish_probe = func():
		if DirAccess.rename_absolute(replacement, primary) == OK:
			entered.post()
		OS.delay_msec(200)
	var scheduler := Store.SaveScheduler.new()
	scheduler.configure(store)
	scheduler.request()
	scheduler.poll(capture.bind(book))
	var deadline := Time.get_ticks_msec() + 5000
	var parked := false
	while Time.get_ticks_msec() < deadline:
		if entered.try_wait():
			parked = true
			break
		OS.delay_usec(100)
	check(parked, "worker reached the first publication gap")
	if parked:
		check(store.disk_revision_changed(), "first revision check waits for publication and detects an external replacement")
	var finished := scheduler.flush(capture.bind(book))
	check(finished.get("result") == OK, "the first worker finished its commit")
	check(store.disk_revision_changed(), "external replacement remains detectable")
	check(FileAccess.get_file_as_string(directory.path_join(Store.BACKUP)) == envelope(book),
		"the first worker's backup survives the external primary replacement")

func stress() -> void:
	var store := Store.new()
	check(store.configure(args()), "stress profile configured")
	var primary := profile.path_join(Store.PRIMARY)
	var small := ledger()
	small.collect("fixed-wood", "wood")
	check(store.commit(small) == OK, "fixed fixture commits")
	var fixed_bytes := envelope(small)
	check(FileAccess.get_file_as_string(primary) == fixed_bytes and
		store.revision == JSON.stringify(small.snapshot()).sha256_text() and
		store._verified_file_sha == fixed_bytes.sha256_text(), "fixed fixture keeps envelope, checksum and revision bytes")
	var large := ledger()
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var suffix := "x".repeat(450)
	for i in 600:
		large.collect("thread-%d-%d-%s" % [i, rng.randi(), suffix], "wood")
	var scheduler := Store.SaveScheduler.new()
	scheduler.configure(store, func(): return now)
	var reads := 0
	var false_positives := 0
	for i in ITERATIONS:
		var book := small if i % 2 == 0 else large
		if i % 2 == 0:
			small.collect("small-%d" % i, "wood")
		else:
			large.deposit("wood")
		scheduler.request()
		now += scheduler.MIN_INTERVAL_MSEC
		scheduler.poll(capture.bind(book))
		while not WorkerThreadPool.is_task_completed(scheduler.task_id):
			false_positives += int(store.disk_revision_changed())
			reads += 1
			OS.delay_usec(100)
		var finished := scheduler.poll(capture.bind(book))
		check(finished.get("result") == OK and finished.get("state") == book.snapshot(), "worker state at iteration %d" % i)
		false_positives += int(store.disk_revision_changed())
	check(reads >= ITERATIONS and false_positives == 0, "300 commits race observations without false positives")
	var reader := FileAccess.open_compressed(primary, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	check(reader != null, "600 receipts use the compressed path")
	if reader:
		check(reader.get_as_text() == envelope(large), "cached receipts produce canonical envelope bytes")
		reader.close()
	check(store._receipt_history.size() == 600 and not store._encoded_receipts.is_empty(), "600 receipts populated the cache")

	scheduler.request()
	now += scheduler.MIN_INTERVAL_MSEC
	scheduler.poll(capture.bind(large)) # Same digest.
	large.deposit("wood")
	scheduler.request()
	var newest := scheduler.flush(capture.bind(large))
	check(newest.get("result") == OK and newest.get("state") == large.snapshot(), "flush returns the newest queued state after an unchanged commit")
	var foreign := Store.new()
	var takeover := ledger()
	check(foreign.configure(args()) and foreign.load_into(takeover) == OK, "separate store loads the same revision")
	takeover.collect("foreign-write", "stone")
	check(foreign.commit(takeover) == OK and store.disk_revision_changed(), "separate store publishes a detectable foreign revision")
	scheduler.request()
	var stale := scheduler.flush(capture.bind(large))
	check(stale.get("result") == ERR_BUSY and stale.get("state") == newest.get("state"), "failed flush returns ERR_BUSY and preserves committed state")

	check(not scheduler.busy() and store.configure(args()), "configure succeeds with an idle worker")
	check(store.revision.is_empty() and store.committed_state.is_empty() and
		store._verified_file_sha.is_empty() and store._verified_payload_revision.is_empty() and
		store._receipt_history.is_empty() and store._encoded_receipts.is_empty(), "idle configure resets revision, snapshots and receipt caches together")
	check(store.directory == profile and not store.disk_revision_changed(), "idle configure retains the guarded destination without a published revision")

func run() -> void:
	if OS.is_debug_build():
		profile = Session.make_directory()
		first_publish()
		Session.remove_owned(profile)
	snapshot_ownership()
	# The race leaves a verified backup. Stress must start in an empty profile.
	profile = Session.make_directory()
	stress()
	Session.remove_owned(profile)
	print("FIELD_SAVE_THREADS ", JSON.stringify({"iterations": ITERATIONS, "seed": SEED, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
