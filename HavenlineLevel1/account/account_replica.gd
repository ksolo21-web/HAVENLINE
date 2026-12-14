extends RefCounted
## Account-scoped three-way save exchange. The server revision is opaque to
## gameplay. Never combine inventories or compare device clocks.
var session
var gateway
var inflight := false

func _init(owner, adapter) -> void:
	session = owner
	gateway = adapter

static func packet(state: Dictionary) -> Dictionary:
	var payload := JSON.stringify(state, "", true, true)
	return {"payload":payload, "checksum":payload.sha256_text()}

# JSON transports can decode integer revisions as floats. Neither coerce a
# malformed value to revision zero nor round an unsafe compare-exchange key.
static func _revision(reply: Dictionary) -> int:
	var value = reply.get("revision")
	if not (value is int or value is float): return -1
	if not is_finite(float(value)) or value < 0 or value > 9007199254740991 or int(value) != value: return -1
	return int(value)

func _record(owner: String, kind: String) -> String:
	return owner.sha256_text() + "-" + kind + ".bin"

const CLOUD := "cloud"
const KEEP_DEVICE := "device"

## Revisions of the cloud copies staged on this device for `owner`, ascending.
func staged_revisions(owner: String) -> Array[int]:
	var found: Array[int] = []
	var prefix := owner.sha256_text() + "-remote-"
	if not DirAccess.dir_exists_absolute(session.store.directory): return found
	for name in DirAccess.get_files_at(session.store.directory):
		if not name.begins_with(prefix) or not name.ends_with(".bin"): continue
		var digits := name.trim_prefix(prefix).trim_suffix(".bin")
		if digits.is_valid_int() and str(int(digits)) == digits and int(digits) > 0: found.append(int(digits))
	found.sort()
	return found

## Newest staged cloud revision awaiting a restore-or-keep choice, 0 for none.
func pending_choice(owner: String) -> int:
	var all := staged_revisions(owner)
	return all.back() if not all.is_empty() else 0

func _discard_staged(owner: String, at_or_below: int) -> void:
	for revision in staged_revisions(owner):
		if revision <= at_or_below: session.store._erase(_record(owner, "remote-" + str(revision)))

## A staged copy is trusted only if it is the exact server reply that was
## verified at staging time: same owner, revision and checksum over its bytes.
func _load_staged(owner: String, revision: int, book) -> Dictionary:
	var record: Dictionary = session.store._read(_record(owner, "remote-" + str(revision)))
	if record.get("owner") != owner or record.get("status") != "ok" or _revision(record) != revision: return {}
	if not record.get("payload") is String or not record.get("checksum") is String or record.payload.sha256_text() != record.checksum: return {}
	var state = JSON.parse_string(record.payload)
	var probe := preload("res://field_inventory.gd").new()
	if not state is Dictionary or not probe.configure(book.configured_costs) or not probe.restore(state): return {}
	return {"record": record, "state": state}

## Settles the pending cloud copy after an explicit player choice.
## CLOUD: back up this device's progress, hand the verified cloud state to
## `apply` (Callable(state: Dictionary) -> bool, the save/migration path), then
## adopt the cloud revision as the base. KEEP_DEVICE: adopt the cloud revision
## as the base so the next sync deliberately replaces the cloud copy with this
## device. Nothing local changes unless the staged copy still equals what the
## server reports now.
func resolve(book, choice: String, apply: Callable, done: Callable) -> void:
	if inflight:
		done.call({"result":"busy"})
		return
	if choice != CLOUD and choice != KEEP_DEVICE:
		done.call({"result":"invalid_choice"})
		return
	if session.state() != "linked_google" or gateway == null:
		done.call({"result":"offline"})
		return
	var owner: String = session.user_id()
	var epoch: int = session.generation
	var staged := pending_choice(owner)
	if staged == 0:
		done.call({"result":"nothing_staged"})
		return
	inflight = true
	session.bootstrap(func(auth: Dictionary):
		if auth.result != "ready" or epoch != session.generation or owner != session.user_id():
			_finish(done, "offline")
			return
		gateway.read(owner, func(remote: Dictionary):
			if epoch != session.generation or remote.get("owner") != owner or remote.get("status") != "ok":
				_finish(done, "offline")
				return
			# The server must still hold exactly the revision that was staged.
			if _revision(remote) != staged or not remote.get("payload") is String or not remote.get("checksum") is String:
				# The staged copy no longer matches the cloud. Drop it so the
				# next sync stages the current one.
				_discard_staged(owner, staged)
				_finish(done, "stale_remote")
				return
			var candidate := _load_staged(owner, staged, book)
			if candidate.is_empty() or candidate.record.checksum != remote.checksum or candidate.record.payload != remote.payload:
				_discard_staged(owner, staged)
				_finish(done, "invalid_staged")
				return
			if choice == KEEP_DEVICE:
				# Keep a safety copy of the cloud progress it is about to replace.
				var archived: bool = session.store._write(_record(owner, "cloud-kept"), candidate.record)
				if not archived or not session.store._write(_record(owner, "base"), {"revision": staged, "checksum": remote.checksum}):
					_finish(done, "storage_failed")
					return
				_discard_staged(owner, staged)
				_finish(done, "kept_device")
				return
			if not session.store._write(_record(owner, "pre-restore"), packet(book.snapshot())):
				_finish(done, "storage_failed")
				return
			if epoch != session.generation or not apply.is_valid() or apply.call(candidate.state) != true:
				_finish(done, "restore_failed")
				return
			if not session.store._write(_record(owner, "base"), {"revision": staged, "checksum": remote.checksum}):
				_finish(done, "storage_failed")
				return
			_discard_staged(owner, staged)
			_finish(done, "restored")))

## Writes a verified cloud state through the normal save path: the same
## Inventory.restore (with its migrations) and FieldSave.commit (which keeps
## the previous primary as the .bak) every other save uses.
static func commit_to_save(save, costs: Dictionary, state: Dictionary) -> bool:
	var next := preload("res://field_inventory.gd").new()
	return next.configure(costs) and next.restore(state) and save.commit(next) == OK

func _finish(done: Callable, result: String) -> void:
	inflight = false
	done.call({"result":result})

# The adapter implements read(owner, callback) and compare_exchange(owner,
# previous_revision, packet, callback). Never POST a snapshot as a W1 grant.
func sync(book, done: Callable) -> void:
	if inflight:
		done.call({"result":"busy"})
		return
	if session.state() != "linked_google" or gateway == null:
		done.call({"result":"offline"})
		return
	var owner: String = session.user_id()
	var epoch: int = session.generation
	var local := packet(book.snapshot())
	var base: Dictionary = session.store._read(_record(owner, "base"))
	if not session.store._write(_record(owner, "local"), local):
		done.call({"result":"storage_failed"})
		return
	inflight = true
	session.bootstrap(func(auth: Dictionary):
		if auth.result != "ready" or epoch != session.generation or owner != session.user_id():
			_finish(done, "offline")
			return
		gateway.read(owner, func(remote: Dictionary):
			if epoch != session.generation or remote.get("owner") != owner or remote.get("status") != "ok":
				_finish(done, "offline")
				return
			var revision := _revision(remote)
			if revision < 0 or (revision > 0 and not remote.get("payload") is String):
				_finish(done, "invalid_remote")
				return
			var previous := int(base.get("revision", 0))
			if revision < previous or (revision == previous and previous > 0 and base.checksum != remote.get("checksum")):
				_finish(done, "stale_remote")
				return
			if revision > 0:
				var body: String = remote.get("payload", "")
				var state = JSON.parse_string(body)
				var probe := preload("res://field_inventory.gd").new()
				if body.sha256_text() != remote.get("checksum") or not state is Dictionary or not probe.configure(book.configured_costs) or not probe.restore(state):
					_finish(done, "invalid_remote")
					return
				if remote.checksum == local.checksum:
					_ack(owner, revision, local.checksum, done)
					return
				if revision > previous:
					# Keep both versions. A remote candidate must be restored at
					# a save boundary, never over an actively changing world.
					if not session.store._write(_record(owner, "remote-" + str(revision)), remote):
						_finish(done, "storage_failed")
						return
					# Only the newest cloud copy can still be chosen.
					_discard_staged(owner, revision - 1)
					var unchanged: bool = base.get("checksum") == packet(book.snapshot()).checksum
					_finish(done, "restore_ready" if unchanged else "conflict")
					return
			elif remote.has("payload") or remote.has("checksum"):
				_finish(done, "invalid_remote")
				return
			gateway.compare_exchange(owner, revision, local, func(reply: Dictionary):
				if epoch == session.generation and reply.get("owner") == owner and reply.get("status") == "conflict" and _revision(reply) > revision:
					# Next sync stages the winning remote. Never retry
					# a contested upload against a blindly advanced revision.
					_finish(done, "conflict")
					return
				if epoch != session.generation or reply.get("owner") != owner or reply.get("status") != "ok" or reply.get("checksum") != local.checksum or _revision(reply) <= revision:
					_finish(done, "retry")
					return
				_ack(owner, int(reply.revision), local.checksum, done))))

func _ack(owner: String, revision: int, checksum: String, done: Callable) -> void:
	var saved: bool = session.store._write(_record(owner, "base"), {"revision": revision, "checksum": checksum})
	if saved: _discard_staged(owner, revision)
	_finish(done, "synced" if saved else "storage_failed")
