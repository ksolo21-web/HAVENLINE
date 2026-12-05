extends RefCounted
## Deterministic Lane C transaction fixture, not a real session or transport.
## The caller must never dispatch the bytes from this fixture to any backend.

const Fence = preload("rpc_fixture_fence.gd")
const FIXTURE_CONTRACT_VERSION := 1
enum State { SIGNED_OUT, VERIFYING, READY, IN_FLIGHT, UNCERTAIN, STALE, HELD, RATE_LIMITED, OUTAGE, PAUSED }

var _epoch := 0
var _state: State = State.SIGNED_OUT
var _accepted := {}
var _revision := -1
var _pending := {}
var _used_requests := {}
var _time_high_water := -1

func state() -> State:
	return _state

func epoch() -> int:
	return _epoch

func accepted() -> Dictionary:
	return _accepted.duplicate(true)

func revision() -> int:
	return _revision

func time_high_water() -> int:
	return _time_high_water

func begin_session() -> int:
	_epoch += 1
	_state = State.VERIFYING
	_accepted.clear()
	_pending.clear()
	_used_requests.clear()
	_revision = -1
	_time_high_water = -1
	return _epoch

func sign_out() -> void:
	begin_session()
	_state = State.SIGNED_OUT

func verify_reentry(epoch_id: int, profile_verified: bool, integrity_verified: bool, checkpoint: Dictionary) -> bool:
	if not _matches(epoch_id) or _state not in [State.VERIFYING, State.OUTAGE, State.PAUSED, State.STALE, State.RATE_LIMITED]:
		return false
	if not _pending.is_empty() or not profile_verified or not integrity_verified or not _valid_checkpoint(checkpoint):
		return false
	if checkpoint.revision < _revision:
		return false
	# A same-revision but different body is not a reliable recovery witness.
	if checkpoint.revision == _revision and checkpoint.payload != _accepted:
		return false
	_set_accepted(checkpoint)
	return true

func observe_server_time(epoch_id: int, trusted_seconds: int) -> bool:
	if not _matches(epoch_id) or _revision < 0 or trusted_seconds <= 0 or trusted_seconds < _time_high_water:
		return false
	_time_high_water = trusted_seconds
	return true

func stage_write(epoch_id: int, args: Dictionary, integrity_verified: bool) -> String:
	if not _matches(epoch_id) or _state != State.READY or not integrity_verified or not _pending.is_empty():
		return ""
	if not Fence.inspect(Fence.Intent.WRITE_SAVE, args, _epoch, epoch_id).shape_valid or args.p_expected_revision != _revision:
		return ""
	if _used_requests.has(args.p_request_id):
		return ""
	_used_requests[args.p_request_id] = true
	var encoded := JSON.stringify(args, "", true, true)
	_pending = {"digest": encoded.sha256_text(), "args": args.duplicate(true)}
	_state = State.IN_FLIGHT
	return _pending.digest

func acknowledge(epoch_id: int, request_digest: String, outcome: State, checkpoint := {}) -> bool:
	if not _matches_pending(epoch_id, request_digest) or _state != State.IN_FLIGHT:
		return false
	match outcome:
		State.READY:
			return _accept_pending(checkpoint)
		State.UNCERTAIN:
			_state = State.UNCERTAIN
		State.STALE, State.HELD, State.RATE_LIMITED:
			# Only an explicitly authoritative no-write outcome may clear the
			# pending transaction. Preserve the last verified checkpoint.
			_pending.clear()
			_state = outcome
		_:
			return false
	return true

func interrupt(epoch_id: int, outcome: State) -> bool:
	if not _matches(epoch_id) or _state == State.SIGNED_OUT or outcome not in [State.OUTAGE, State.PAUSED]:
		return false
	# Outage/pause cannot down-rank a server hold or an unsettled write.
	if _state == State.HELD:
		return false
	_state = outcome if _pending.is_empty() else State.UNCERTAIN
	return true

func reconcile_read(epoch_id: int, request_digest: String, checkpoint: Dictionary) -> bool:
	# A detached fixture response with this digest models explicit receipt
	# evidence. A revision increase alone cannot prove an uncertain write.
	if not _matches_pending(epoch_id, request_digest) or _state != State.UNCERTAIN:
		return false
	return _accept_pending(checkpoint)

func _matches(epoch_id: int) -> bool:
	return OS.is_debug_build() and epoch_id > 0 and epoch_id == _epoch

func _matches_pending(epoch_id: int, digest: String) -> bool:
	return _matches(epoch_id) and not _pending.is_empty() and digest == _pending.digest

func _accept_pending(checkpoint: Dictionary) -> bool:
	if not _valid_checkpoint(checkpoint) or checkpoint.revision != _revision + 1:
		return false
	if checkpoint.payload != _pending.args.p_payload:
		return false
	_set_accepted(checkpoint)
	return true

func _set_accepted(checkpoint: Dictionary) -> void:
	_revision = checkpoint.revision
	_accepted = checkpoint.payload.duplicate(true)
	_pending.clear()
	_state = State.READY

func _valid_checkpoint(checkpoint: Dictionary) -> bool:
	if checkpoint.size() != 2 or not checkpoint.has_all(["revision", "payload"]):
		return false
	var payload: Variant = checkpoint.payload
	return (
		Fence._is_nonnegative_integer(checkpoint.revision)
		and typeof(payload) == TYPE_DICTIONARY and payload.size() == 2
		and Fence._is_nonnegative_integer(payload.get("fixture_progress"))
		and Fence._is_nonnegative_integer(payload.get("fixture_stock"))
	)
