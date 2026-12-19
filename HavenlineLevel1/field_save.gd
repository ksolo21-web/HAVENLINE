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
var _last_backup_sha := ""
var _receipt_history := {}
var _encoded_receipts := ""
## The scene already displays the reset notice for a safely backed-up reset.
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

const Migrations = preload("res://save_migrations.gd")
const BACKUP := "field-inventory-v1.bak"
const MAX_BYTES := 32 * 1024 * 1024
const CORRUPT := "field-inventory-v1.corrupt-%d.json"
var recovery_outcome := ""
var recovery_notice := ""
var _backup_read_only := false
var _json_strings := RegEx.create_from_string(r'"(?:[^"\\]++|\\.)*+"\s*(:)?')
var _utf8 := RegEx.create_from_string(r'\A(?:[\x01-\x7f]++|[\xc2-\xdf][\x80-\xbf]|\xe0[\xa0-\xbf][\x80-\xbf]|[\xe1-\xec\xee-\xef][\x80-\xbf]{2}|\xed[\x80-\x9f][\x80-\xbf]|\xf0[\x90-\xbf][\x80-\xbf]{2}|[\xf1-\xf3][\x80-\xbf]{3}|\xf4[\x80-\x8f][\x80-\xbf]{2})*+\z')

func requested(args: PackedStringArray) -> bool:
	return guard.requested(args)

func configure(args: PackedStringArray) -> bool:
	recovery_outcome = ""
	recovery_notice = ""
	_backup_read_only = false
	playground_reset = false
	directory = ""
	revision = ""
	_verified_file_sha = ""
	_verified_payload_revision = ""
	committed_state = {}
	_last_backup_sha = ""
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

# GCPF uses a table of independently compressed Zstd frames. Check all lengths
# before allocating so a torn header cannot control Godot's allocation size.
func _file_bytes(path: String) -> PackedByteArray:
	var f := FileAccess.open(path, FileAccess.READ)
	if not f or f.get_length() == 0 or f.get_length() > MAX_BYTES: return []
	var raw := f.get_buffer(f.get_length())
	if raw.size() < 4 or raw.decode_u32(0) != 0x46504347: return raw
	if raw.size() < 24 or raw.decode_u32(4) != FileAccess.COMPRESSION_ZSTD or raw.decode_u32(raw.size()-4) != 0x46504347: return []
	var block := raw.decode_u32(8)
	var total := raw.decode_u32(12)
	if block <= 0 or block > MAX_BYTES or total <= 0 or total > MAX_BYTES: return []
	var count := int(total / block) + 1
	var offset := 16 + 4 * count
	if offset > raw.size() - 4: return []
	var out := PackedByteArray()
	for i in count:
		var size := raw.decode_u32(16 + 4*i)
		if size < 4 or size > raw.size() - 4 - offset or raw.decode_u32(offset) != 0xfd2fb528: return []
		var frame := raw.slice(offset, offset + size)
		offset += size
		var expected := mini(block, total - out.size())
		if expected == 0:
			if frame.hex_encode() != "28b52ffd2000010000": return []
		else:
			var decoded := frame.decompress(expected, FileAccess.COMPRESSION_ZSTD)
			if decoded.size() != expected: return []
			out.append_array(decoded)
	return out if offset == raw.size()-4 and out.size() == total else PackedByteArray()

func _members(value: Variant) -> int:
	var count := 0
	if value is Dictionary:
		count = value.size()
		for item in value.values():
			count += _members(item)
	elif value is Array:
		for item in value: count += _members(item)
	return count

func _object(text: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary: return {}
	# Godot accepts duplicate JSON members using the last value. Lex every
	# quoted string (including escaped quotes), counting only actual keys.
	var keys := 0
	var offset := 0
	while true:
		var token := _json_strings.search(text, offset)
		if not token: break
		if token.get_start(1) >= 0: keys += 1
		offset = token.get_end()
	return json.data if keys == _members(json.data) else {}

func _envelope(path: String) -> Dictionary:
	var bytes := _file_bytes(path)
	if bytes.is_empty(): return {}
	# Latin-1 exposes every raw byte to this UTF-8 grammar without lossy decoding.
	var octets := bytes.get_string_from_ascii()
	if octets.length() != bytes.size() or not _utf8.search(octets): return {}
	var envelope := _object(bytes.get_string_from_utf8())
	if not envelope.has_all(["format","sha256","payload"]): return {}
	if Migrations.version_of(envelope.format)!=1 or not envelope.payload is String or not envelope.sha256 is String: return {}
	if envelope.sha256 != envelope.payload.sha256_text(): return {}
	return envelope

# Archived workshop QA explicitly imports a historical ledger in memory. Its
# version probe and _read() retain that contract; live recovery never uses it.
func _payload_version(path: String) -> int:
	if not FileAccess.file_exists(path): return -1
	var envelope := _envelope(path)
	if envelope.is_empty(): return -1
	return Migrations.version_of(_object(envelope.payload).get("version"))

func _read(inventory: Inventory, path: String, verified_revision := "", decode_legacy := true) -> Dictionary:
	var envelope := _envelope(path)
	if envelope.is_empty(): return {}
	if verified_revision != "" and envelope.sha256 == verified_revision: return {"revision":verified_revision}
	var data := _object(envelope.payload)
	var number: Variant = data.get("version")
	if (number is int or number is float) and is_finite(float(number)) and number > Inventory.SAVE_VERSION and number == floor(number):
		return {"version":Inventory.SAVE_VERSION + 1}
	if envelope.size() != 3: return {}
	var version := Migrations.version_of(number)
	if version < 1 or (version == 1 and not Migrations.finite_tree(data)): return {}
	if not decode_legacy and version >= 2 and version < 17:
		return {"version":version}
	var next := Inventory.new()
	if not next.configure(inventory.configured_costs) or not next.restore(data): return {}
	# JSON number normalization alone is not a migration. A false positive
	# here would compete with the interrupted purchase for its writer lock.
	return {"state":next.snapshot(), "revision":envelope.sha256, "version":version,
		"missions_changed":next.campaign and next.missions_changed,
		"retired_locked_vehicles":next.retired_locked_vehicles}

# Under the process claim, publish a byte-for-byte verified copy via rename.
# An abandoned internal stage is never opened for truncation through a link.
func _copy_locked(source: String, destination: String) -> Error:
	var dir := DirAccess.open(directory)
	var lock := DirAccess.open(directory.path_join(LOCK))
	if not lock or lock.is_link("copy.stage") or dir.is_link(destination): return ERR_UNAUTHORIZED
	var temp := directory.path_join(LOCK).path_join("copy.stage")
	if lock.file_exists("copy.stage") and lock.remove("copy.stage") != OK: return ERR_CANT_CREATE
	var err := DirAccess.copy_absolute(source,temp)
	if err == OK:
		var digest := FileAccess.get_sha256(source)
		if digest.is_empty() or FileAccess.get_sha256(temp) != digest: err = ERR_FILE_CORRUPT
	if err == OK: err = DirAccess.rename_absolute(temp,directory.path_join(destination))
	if err != OK and FileAccess.file_exists(temp): DirAccess.remove_absolute(temp)
	return err

func _preserve_locked(source: String) -> Error:
	var dir := DirAccess.open(directory)
	var digest := FileAccess.get_sha256(source)
	if digest.is_empty(): return ERR_FILE_CANT_READ
	var available := ""
	for number in range(1,4):
		var name := CORRUPT % number
		if dir.is_link(name) or dir.dir_exists(name): return ERR_UNAUTHORIZED
		if not dir.file_exists(name):
			if available.is_empty(): available = name
		elif FileAccess.get_sha256(directory.path_join(name)) == digest: return OK
	# Never evict someone's only copy to make room for another damaged file.
	if available.is_empty(): return ERR_OUT_OF_MEMORY
	return _copy_locked(source,available)

func _refuse_newer() -> Error:
	recovery_outcome = "refused-newer"
	recovery_notice = "This save requires a newer version of Havenline."
	if native_profile: push_warning(recovery_notice)
	return ERR_UNAVAILABLE

func _recover_locked(inventory: Inventory, path: String) -> Error:
	var dir := DirAccess.open(directory)
	if not _safe() or dir.is_link(BACKUP) or dir.is_link(Progress.PLAYGROUND_RESET_BACKUP): return ERR_UNAUTHORIZED
	var present := dir.file_exists(PRIMARY)
	var current := _read(inventory,path,"",false) if present else {}
	var version: int = current.get("version",-1)
	if version > Inventory.SAVE_VERSION: return _refuse_newer()
	if current.has("state"): return ERR_BUSY # A different writer repaired it before the claim.
	var old := version >= 2 and version < 17
	var backup_path := directory.path_join(BACKUP)
	var backup := _read(inventory,backup_path,"",false) if dir.file_exists(BACKUP) else {}
	if backup.get("version",-1) > Inventory.SAVE_VERSION: return _refuse_newer()
	if present:
		var kept := _preserve_locked(path)
		if kept != OK:
			if kept == ERR_OUT_OF_MEMORY and not old and backup.has("state") and inventory.restore(backup.state):
				_backup_read_only = true
				recovery_outcome = "loaded-from-backup"
				recovery_notice = "Backup opened read-only. Three earlier damaged saves have been preserved."
				return OK
			return kept
	if not old and backup.has("state"):
		var restored := _copy_locked(backup_path,PRIMARY)
		if restored != OK: return restored
		recovery_outcome = "loaded-from-backup"
		recovery_notice = "Restored the previous verified save."
		return OK
	if not present: return ERR_FILE_NOT_FOUND
	if old and not dir.file_exists(Progress.PLAYGROUND_RESET_BACKUP):
		var kept := _copy_locked(path,Progress.PLAYGROUND_RESET_BACKUP)
		if kept != OK: return kept
	# A reset cannot leave a prior backup which would resurrect an older camp.
	if dir.file_exists(BACKUP):
		var kept := _preserve_locked(backup_path)
		if kept != OK: return kept
		var removed := dir.remove(BACKUP)
		if removed != OK: return removed
	var fresh := Inventory.new()
	if not fresh.configure(inventory.configured_costs): return ERR_INVALID_DATA
	var removed := dir.remove(PRIMARY)
	if removed != OK: return removed
	revision = ""
	if not inventory.restore(fresh.snapshot()): return ERR_INVALID_DATA
	playground_reset = true
	recovery_outcome = "reset-with-backup"
	recovery_notice = "The previous save was preserved before starting a fresh camp."
	return ERR_FILE_NOT_FOUND

func load_into(inventory: Inventory) -> Error:
	if flush_pending.is_valid(): flush_pending.call()
	_backup_read_only = false
	_verified_file_sha = ""
	_verified_payload_revision = ""
	if not _safe():
		return ERR_UNAUTHORIZED
	var path := directory.path_join(PRIMARY)
	playground_reset = false
	recovery_outcome = ""
	recovery_notice = ""
	var dir := DirAccess.open(directory)
	if dir.is_link(BACKUP): return ERR_UNAUTHORIZED
	var current := _read(inventory,path,"",false) if dir.file_exists(PRIMARY) else {}
	if current.get("version",-1) > Inventory.SAVE_VERSION: return _refuse_newer()
	if not current.has("state"):
		# A backup can be the only surviving slot after an interrupted
		# write or reinstall. Validate and restore it under the writer lock.
		if not dir.file_exists(PRIMARY) and not dir.file_exists(BACKUP):
			revision = ""
			return ERR_FILE_NOT_FOUND
		# An active journal must surface external replacement instead of
		# destroying competing writes; recovery starts from a cold store.
		if not revision.is_empty() and current.is_empty(): return ERR_FILE_CORRUPT
		if not _claim(dir): return ERR_BUSY
		var result := _recover_locked(inventory,path)
		_release(dir)
		if result != OK or _backup_read_only: return result
		current = _read(inventory,path,"",false)
		if not current.has("state"): return ERR_FILE_CORRUPT
	# Defer optional mission publication to the next normal save when a
	# transaction owns the stage. Never adopt its lock just to backfill.
	var publish_missions: bool = current.get("missions_changed", false) and not dir.dir_exists(LOCK)
	if current.version == 17 or current.get("retired_locked_vehicles", false) or publish_missions:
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
		if not inventory.restore(current.state): return ERR_FILE_CORRUPT
		if current.get("retired_locked_vehicles", false):
			print("Removed locked vehicle ownership and payment receipts from the saved camp.")
		if recovery_outcome.is_empty(): recovery_outcome = "loaded"
		return OK
	if not inventory.restore(current.state):
		return ERR_FILE_CORRUPT
	revision = current.revision
	# Deferred mission repairs have not yet reached the primary. Do not
	# classify the first unlocked commit as a byte-preserving no-op.
	committed_state = {} if current.get("missions_changed", false) else inventory.snapshot()
	_verified_file_sha = FileAccess.get_sha256(path)
	_verified_payload_revision = current.revision
	if recovery_outcome.is_empty(): recovery_outcome = "loaded"
	return OK

## True when another writer has replaced the journal since this store last
## loaded or committed it. Checked on the main thread so a coalesced save
## cannot credit a pickup and only discover ERR_BUSY 750 ms later.
func disk_revision_changed() -> bool:
	if not _safe():
		return false
	var path := directory.path_join(PRIMARY)
	var lock_start := Time.get_ticks_usec()
	_publish.lock()
	preload("res://field_wait_trace.gd").finish(&"FieldSave.publish_lock", lock_start)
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

func write_access_available() -> bool:
	if _backup_read_only or not _safe(): return false
	var dir := DirAccess.open(directory)
	if not _claim(dir): return false
	_release(dir)
	return true

func commit(inventory: Inventory) -> Error:
	if _backup_read_only: return ERR_FILE_NO_PERMISSION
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
	_release(dir)
	return result

func _release(dir: DirAccess) -> void:
	var locked := DirAccess.open(directory.path_join(LOCK))
	if locked:
		for stage in ["inventory.stage","copy.stage"]:
			if locked.file_exists(stage) or locked.is_link(stage): locked.remove(stage)
	dir.remove(LOCK.path_join("owner-" + str(OS.get_process_id())))
	dir.remove(LOCK)

func _write_locked(inventory: Inventory) -> Error:
	var path := directory.path_join(PRIMARY)
	var previous_revision := ""
	var previous_primary := FileAccess.file_exists(path)
	var observed_sha := FileAccess.get_sha256(path) if previous_primary else ""
	if previous_primary:
		# Compare the complete on-disk file with the last byte-verified stage.
		# A changed primary always takes the checksum and stale-writer path.
		if not _verified_file_sha.is_empty() and observed_sha == _verified_file_sha:
			previous_revision = _verified_payload_revision
		else:
			var current := _read(inventory,path,revision)
			if current.get("version",-1) > Inventory.SAVE_VERSION: return _refuse_newer()
			if not current.has("revision"): return ERR_FILE_CORRUPT
			previous_revision = current.revision
	if previous_revision != revision:
		return ERR_BUSY
	var pending := Inventory.new()
	if not pending.configure(inventory.configured_costs) or not pending.restore(inventory.snapshot()):
		return ERR_INVALID_DATA
	var snapshot := pending.snapshot()
	# Keep historical number spelling, whitespace and compression on a no-op.
	if not revision.is_empty() and snapshot == committed_state: return OK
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
	if envelope.to_utf8_buffer().size() > MAX_BYTES: return ERR_OUT_OF_MEMORY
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
	var dir := DirAccess.open(directory)
	if dir.file_exists(PRIMARY) != previous_primary or (previous_primary and FileAccess.get_sha256(path) != observed_sha):
		return _refuse_newer() if _payload_version(path) > Inventory.SAVE_VERSION else ERR_BUSY
	if dir.is_link(BACKUP): error = ERR_UNAUTHORIZED
	elif dir.file_exists(BACKUP) and (not previous_primary or _last_backup_sha.is_empty() or FileAccess.get_sha256(directory.path_join(BACKUP)) != _last_backup_sha):
		var previous_backup := _read(inventory,directory.path_join(BACKUP),"",false)
		if previous_backup.get("version",-1) > Inventory.SAVE_VERSION: error = _refuse_newer()
		# A fresh writer must load the surviving revision before replacing it.
		elif not previous_primary and previous_backup.has("state"): error = ERR_BUSY
		elif not previous_backup.has("state"): error = _preserve_locked(directory.path_join(BACKUP))
	if error == OK:
		error = _copy_locked(path if previous_primary else stage,BACKUP)
		if error == OK: _last_backup_sha = FileAccess.get_sha256(directory.path_join(BACKUP))
	if error != OK:
		DirAccess.remove_absolute(stage)
		return error
	var lock_start := Time.get_ticks_usec()
	_publish.lock()
	preload("res://field_wait_trace.gd").finish(&"FieldSave.publish_lock", lock_start)
	if dir.file_exists(PRIMARY) != previous_primary or (previous_primary and FileAccess.get_sha256(path) != observed_sha):
		error = ERR_BUSY
	else:
		error = DirAccess.rename_absolute(stage, path)
	if error == OK and FileAccess.get_sha256(path) != stage_sha: error = ERR_FILE_CORRUPT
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
		var start := Time.get_ticks_usec()
		WorkerThreadPool.wait_for_task_completion(task_id)
		preload("res://field_wait_trace.gd").finish(&"SaveScheduler.wait_for_task_completion", start)
		task_id = -1
		_costs = {}
		_state = {}
		return {"result": _worker_result, "state": store.committed_state, "thread": _worker_thread}
