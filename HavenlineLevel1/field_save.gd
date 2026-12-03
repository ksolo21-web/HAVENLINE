extends RefCounted

# Opt-in, isolated profile. The parent scene's opening save uses its own filename.
const Profile = preload("res://opening_save.gd")
const Inventory = preload("res://field_inventory.gd")
const Progress = preload("res://field_progression.gd")
const PRIMARY := "field-inventory-v1.json"
const LOCK := "field-inventory-v1.lock"
const COMPRESS_AT := 256 * 1024
const APP_DIRECTORY := "Havenline-Level-1-Settlement-Trial"
# The profile owner configures the store with its writer idle. Scene loads
# drain the worker via flush_pending. Standalone callers must wait before
# loading or reconfiguring a store with a scheduler of their own.
# The on-disk claim admits one writer. Only that writer uses the receipt
# cache; the scheduler reads committed_state after joining its task.
# _publish protects the rename and the revision read by the live observer.
var native_profile := false
var guard := Profile.new()
var directory := ""
var revision := ""
var committed_state := {}
var _verified_file_sha := ""
var _verified_payload_revision := ""
var _receipt_history := {}
var _encoded_receipts := ""
## True after load_into renamed a pre-v17 profile (Kaleb 30 Nov: reset, never migrate).
var playground_reset := false
## Set by field_opening once the coalesced writer runs: any journal read first
## writes pending state (Warden 0.10.8 gate: test_oil/test_truck journal reads).
var flush_pending := Callable()
## 0.10.11 (Warden 0.10.9 G1, official_test_truck run 7): the worker commit
## publishes PRIMARY with a rename and only then records its sha. The main
## thread's disk_revision_changed() could read the new file against the old
## sha in that gap and report this process's own save as a foreign writer
## (ERR_BUSY -> persist_blocked). Publishing and that check now share a lock.
var _publish := Mutex.new()
## Test seam only: called inside the publish lock right after the rename.
## Inert unless this is a debug or test build (OS.is_debug_build(), which is true
## for the Godot editor binary the headless suites use and false for release
## exports), so a release APK can never run an injected callable.
var publish_probe := Callable()

func requested(args: PackedStringArray) -> bool:
	return guard.requested(args)

func configure(args: PackedStringArray) -> bool:
	directory = ""
	revision = ""
	_verified_file_sha = ""
	_verified_payload_revision = ""
	committed_state = {}
	_receipt_history = {}
	_encoded_receipts = ""
	native_profile = not guard.requested(args)
	if native_profile:
		if not ProjectSettings.get_setting("application/config/use_custom_user_dir",false) or ProjectSettings.get_setting("application/config/custom_user_dir_name","") != APP_DIRECTORY:
			return false
		directory = OS.get_user_data_dir().path_join("world-one")
		if DirAccess.make_dir_recursive_absolute(directory) != OK: return false
	else:
		if not guard.configure(args): return false
		directory = guard._dir
	return _safe()

func _safe() -> bool:
	if directory.is_empty():
		return false
	# Re-check the disposable sentinel, including symlink guards, on every I/O.
	if native_profile:
		if directory != OS.get_user_data_dir().path_join("world-one"): return false
		var app_folder := DirAccess.open(OS.get_user_data_dir())
		if not app_folder or app_folder.is_link("world-one"): return false
	elif not Profile.new().configure(PackedStringArray([Profile.FLAG + directory])):
		return false
	var dir := DirAccess.open(directory)
	return dir != null and not dir.is_link(PRIMARY) and not dir.is_link(LOCK)

## Version field of the profile at path, or -1 when the file is not a valid
## envelope (left to the normal corrupt-profile path).
func _payload_version(path: String) -> int:
	var f := FileAccess.open(path, FileAccess.READ)
	if not f: return -1
	if f.get_buffer(4).get_string_from_ascii() == "GCPF":
		f = FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
		if not f: return -1
	else:
		f.seek(0)
	# Use JSON.parse, not parse_string: a corrupt probe (qa_field_save's
	# "{bad-field-save") must return -1 quietly and leave lock/writer
	# semantics to load_into/_read, not emit "Parse JSON failed".
	var parsed := JSON.new()
	if parsed.parse(f.get_as_text()) != OK: return -1
	var envelope: Variant = parsed.data
	if not envelope is Dictionary or envelope.get("format") != 1 or not envelope.get("payload") is String: return -1
	if envelope.get("sha256") != String(envelope.payload).sha256_text(): return -1
	if parsed.parse(envelope.payload) != OK: return -1
	var data: Variant = parsed.data
	if not data is Dictionary or not (data.get("version") is float or data.get("version") is int): return -1
	return int(data.version)

## A staged playground profile written before SAVE_VERSION 17 is moved aside
## (overwriting any earlier backup) so the game starts exactly as if no profile
## existed. Version 1 is the unstaged compact journal (qa_field_save); it is
## not a playground profile and still loads through the normal path.
func _reset_stale(path: String) -> bool:
	var version := _payload_version(path)
	if version < 2 or version >= 17: return false
	var dir := DirAccess.open(directory)
	if not dir or dir.is_link(Progress.PLAYGROUND_RESET_BACKUP): return false
	if dir.file_exists(Progress.PLAYGROUND_RESET_BACKUP) and dir.remove(Progress.PLAYGROUND_RESET_BACKUP) != OK: return false
	if dir.rename(PRIMARY, Progress.PLAYGROUND_RESET_BACKUP) != OK: return false
	playground_reset = true
	return true

func _read(inventory: Inventory, path: String, verified_revision := "") -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if not f:
		return {}
	# Small and historical slots are plain JSON. Large receipt histories use
	# Godot's seekable block compression under the same atomic save contract.
	if f.get_buffer(4).get_string_from_ascii() == "GCPF":
		f = FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
		if not f: return {}
	else:
		f.seek(0)
	var parsed := JSON.new()
	if parsed.parse(f.get_as_text()) != OK:
		return {}
	var envelope: Variant = parsed.data
	if not envelope is Dictionary or envelope.get("format") != 1 or not envelope.get("payload") is String:
		return {}
	var payload: String = envelope.payload
	var digest := payload.sha256_text()
	if envelope.get("sha256") != digest:
		return {}
	# Both the existing revision and a just-staged payload already passed
	# conservation validation. Still read and hash the actual on-disk bytes.
	if digest == verified_revision:
		return {"revision":digest}
	var next := Inventory.new()
	if parsed.parse(payload) != OK or not next.configure(inventory.configured_costs) or not next.restore(parsed.data):
		return {}
	return {"state":next.snapshot(), "revision":digest, "version":int(parsed.data.version)}

func load_into(inventory: Inventory) -> Error:
	if flush_pending.is_valid(): flush_pending.call()
	_verified_file_sha = ""
	_verified_payload_revision = ""
	if not _safe():
		return ERR_UNAUTHORIZED
	var path := directory.path_join(PRIMARY)
	if not FileAccess.file_exists(path) or _reset_stale(path):
		revision = ""
		return ERR_FILE_NOT_FOUND
	var current := _read(inventory, path)
	if current.is_empty(): return ERR_FILE_CORRUPT
	if current.version == 17:
		# Publish under the usual writer lock using the original file digest.
		# A failed or competing write leaves the caller and old file intact.
		var migrated := Inventory.new()
		if not migrated.configure(inventory.configured_costs) or not migrated.restore(current.state):
			return ERR_FILE_CORRUPT
		var prior_revision := revision
		revision = current.revision
		var result := commit(migrated)
		if result != OK:
			revision = prior_revision
			return result
		return OK if inventory.restore(current.state) else ERR_FILE_CORRUPT
	if not inventory.restore(current.state):
		return ERR_FILE_CORRUPT
	revision = current.revision
	_verified_file_sha = FileAccess.get_sha256(path)
	_verified_payload_revision = current.revision
	return OK

## True when another writer has replaced the journal since this store last
## loaded or committed it. Checked on the main thread so a coalesced save
## cannot credit a pickup and only discover ERR_BUSY 750 ms later.
func disk_revision_changed() -> bool:
	if not _safe():
		return false
	var path := directory.path_join(PRIMARY)
	_publish.lock()
	var changed := not revision.is_empty() and (not FileAccess.file_exists(path) or
		(not _verified_file_sha.is_empty() and FileAccess.get_sha256(path) != _verified_file_sha))
	_publish.unlock()
	return changed

func _claim(dir: DirAccess) -> bool:
	var own := "owner-" + str(OS.get_process_id())
	var candidate := LOCK + "-" + str(OS.get_process_id()) + "-" + str(Time.get_ticks_usec())
	if dir.make_dir(candidate) != OK:
		return false
	var marker := FileAccess.open(directory.path_join(candidate).path_join(own), FileAccess.WRITE)
	if not marker:
		dir.remove(candidate)
		return false
	marker.close()
	# Rename a nonempty directory. Concurrent contenders cannot replace an
	# existing nonempty lock. A process killed before this point owns nothing.
	if dir.rename(candidate, LOCK) == OK:
		return true
	dir.remove(candidate.path_join(own))
	dir.remove(candidate)
	if dir.is_link(LOCK):
		return false
	var locked := DirAccess.open(directory.path_join(LOCK))
	if not locked:
		return false
	for name in locked.get_files():
		if not name.begins_with("owner-") or locked.is_link(name):
			continue
		var token := name.trim_prefix("owner-")
		if not token.is_valid_int() or int(token) <= 0 or _owner_alive(int(token)):
			return false
		# One contender can rename this precise dead-owner marker and adopt
		# the interrupted lock. The published primary remains intact.
		return locked.rename(name, own) == OK
	return false

func _owner_alive(pid: int) -> bool:
	if native_profile: return OS.is_process_running(pid)
	if OS.get_name() == "Linux":
		return DirAccess.dir_exists_absolute("/proc/" + str(pid))
	# The disposable-profile policy is Unix-only. Signal zero tests process
	# existence without sending any signal to it.
	return OS.execute("kill", PackedStringArray(["-0", str(pid)])) == 0

func commit(inventory: Inventory) -> Error:
	if not _safe():
		return ERR_UNAUTHORIZED
	var dir := DirAccess.open(directory)
	if not _claim(dir):
		return ERR_BUSY
	var locked := DirAccess.open(directory.path_join(LOCK))
	var result := OK
	if locked.is_link("inventory.stage"):
		result = ERR_UNAUTHORIZED
	elif locked.file_exists("inventory.stage"):
		result = locked.remove("inventory.stage")
	if result == OK:
		result = _write_locked(inventory)
	dir.remove(LOCK.path_join("owner-" + str(OS.get_process_id())))
	dir.remove(LOCK)
	return result

func _write_locked(inventory: Inventory) -> Error:
	var path := directory.path_join(PRIMARY)
	var previous_revision := ""
	if FileAccess.file_exists(path):
		# Compare the complete on-disk file with the last byte-verified stage.
		# A changed primary always takes the checksum and stale-writer path.
		if not _verified_file_sha.is_empty() and FileAccess.get_sha256(path) == _verified_file_sha:
			previous_revision = _verified_payload_revision
		else:
			var current := _read(inventory,path,revision)
			if current.is_empty():
				return ERR_FILE_CORRUPT
			previous_revision = current.revision
	if previous_revision != revision:
		return ERR_BUSY
	var pending := Inventory.new()
	if not pending.configure(inventory.configured_costs) or not pending.restore(inventory.snapshot()):
		return ERR_INVALID_DATA
	var snapshot := pending.snapshot()
	var payload := _encode_snapshot(snapshot)
	var digest := payload.sha256_text()
	if revision == digest:
		committed_state = snapshot
		return OK
	# The stage lives inside the owned lock directory. Only the verified stage
	# replaces PRIMARY, in a single same-filesystem rename.
	var stage := directory.path_join(LOCK).path_join("inventory.stage")
	var envelope := JSON.stringify({"format":1,"sha256":digest,"payload":payload})
	var file: FileAccess
	var compressed := envelope.length() >= COMPRESS_AT
	if compressed:
		file = FileAccess.open_compressed(stage, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	else:
		file = FileAccess.open(stage, FileAccess.WRITE)
	if not file:
		return FileAccess.get_open_error()
	file.store_string(envelope)
	file.flush()
	var error := file.get_error()
	file.close()
	var stage_sha := ""
	if error == OK:
		stage_sha = _verify_stage(stage,envelope,compressed)
		if stage_sha.is_empty(): error = ERR_FILE_CORRUPT
	if error != OK:
		DirAccess.remove_absolute(stage)
		return error
	# The rename and the sha/revision it publishes are one step for any
	# main-thread disk_revision_changed() check.
	_publish.lock()
	error = DirAccess.rename_absolute(stage, path)
	if error == OK:
		if OS.is_debug_build() and publish_probe.is_valid(): publish_probe.call()
		_verified_file_sha = stage_sha
		_verified_payload_revision = digest
		committed_state = snapshot
		revision = digest
	_publish.unlock()
	if error != OK:
		DirAccess.remove_absolute(stage)
	return error

func _encode_snapshot(state: Dictionary) -> String:
	var receipts: Dictionary = state.collected
	if receipts.size() < 512: return JSON.stringify(state)
	# Stock moves often while these immutable, usually much larger receipts
	# stay identical. Preserve the existing sorted JSON and its exact checksum.
	if _encoded_receipts.is_empty() or _receipt_history != receipts:
		receipts.make_read_only()
		_receipt_history = receipts
		_encoded_receipts = JSON.stringify(receipts)
	var keys := state.keys()
	keys.sort()
	var entries := PackedStringArray()
	for key: String in keys:
		var value := _encoded_receipts if key == "collected" else JSON.stringify(state[key])
		entries.append(JSON.stringify(key)+":"+value)
	return "{"+",".join(entries)+"}"

func _verify_stage(path: String, envelope: String, compressed: bool) -> String:
	var reader := FileAccess.open_compressed(path,FileAccess.READ,FileAccess.COMPRESSION_ZSTD) if compressed else FileAccess.open(path,FileAccess.READ)
	var bytes := envelope.to_utf8_buffer()
	if not reader or reader.get_length()!=bytes.size() or reader.get_buffer(bytes.size())!=bytes:
		return ""
	return FileAccess.get_sha256(path) if compressed else envelope.sha256_text()

## Coalesced, off-main-thread field saves (0.10.8).
##
## Gameplay only marks the profile dirty. At most one commit starts per
## MIN_INTERVAL_MSEC and it runs as a WorkerThreadPool task, so the existing
## checksum compare, staged write, read-back verification and atomic rename in
## field_save.gd never block a rendered frame. Pause and close call flush(),
## which finishes any running task and then commits the newest state before
## the app is suspended or quits.
## (0.10.8: inner class so prepare_runtime.py can rebuild the shipped field_save.gdc.)
class SaveScheduler extends RefCounted:
	const MIN_INTERVAL_MSEC := 750

	var store
	var dirty := false
	var task_id := -1
	var last_start_msec := -1000000
	var commits_started := 0
	var requests := 0
	var clock := Callable()
	var _costs := {}
	var _state := {}
	var _worker_result := OK
	var _worker_thread := -1

	func configure(save_store, now: Callable = Callable()) -> void:
		store = save_store
		clock = now

	func _now() -> int:
		return int(clock.call()) if clock.is_valid() else Time.get_ticks_msec()

	func request() -> void:
		dirty = true
		requests += 1

	## Warden issue 6 (0.10.8): while a transfer is in flight its pieces are
	## only counted in memory; the profile is written once when the transfer
	## ends. A transfer longer than MAX_HOLD_MSEC still saves (crash safety),
	## and pause/close flush() always writes.
	const MAX_HOLD_MSEC := 8000
	var held := false
	var held_since := 0

	func hold(active: bool) -> void:
		if active == held: return
		held = active
		if active:
			held_since = _now()
		elif dirty:
			last_start_msec = -1000000

	func busy() -> bool:
		return task_id >= 0

	## capture() runs on the main thread and returns {"costs":..., "state":...}.
	## Returns {} or {"result": Error, "state": committed snapshot} when a commit
	## finished since the last call.
	func poll(capture: Callable) -> Dictionary:
		var out := {}
		if task_id >= 0 and WorkerThreadPool.is_task_completed(task_id):
			out = _finish()
		var holding := held and _now() - held_since < MAX_HOLD_MSEC
		if dirty and task_id < 0 and not holding and _now() - last_start_msec >= MIN_INTERVAL_MSEC:
			_start(capture.call())
		return out

	## Pause/close path: wait for the running commit, then commit the latest state.
	func flush(capture: Callable) -> Dictionary:
		var out := {}
		if task_id >= 0:
			out = _finish()
		if dirty and (out.is_empty() or out.result == OK):
			_start(capture.call())
			var last := _finish()
			if not last.is_empty(): out = last
		return out

	func _start(captured: Dictionary) -> void:
		dirty = false
		last_start_msec = _now()
		commits_started += 1
		_costs = captured.costs
		_state = captured.state
		task_id = WorkerThreadPool.add_task(_run, false, "Havenline field save")

	func _run() -> void:
		_worker_thread = OS.get_thread_caller_id()
		var copy := Inventory.new()
		if not copy.configure(_costs) or not copy.restore(_state):
			_worker_result = ERR_INVALID_DATA
			return
		_worker_result = store.commit(copy)

	func _finish() -> Dictionary:
		WorkerThreadPool.wait_for_task_completion(task_id)
		task_id = -1
		_costs = {}
		_state = {}
		return {"result": _worker_result, "state": store.committed_state, "thread": _worker_thread}
