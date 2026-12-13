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
	_finish(done, "synced" if saved else "storage_failed")
