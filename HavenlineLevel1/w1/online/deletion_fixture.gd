extends RefCounted
## Deletion UI state fixture. Its outputs cannot dispatch a request or erase data.
## Persistence, trust and cleanup are explicit witness events, not side effects.

enum State { READY, MARK_PENDING, PENDING, UNCERTAIN, PURGE_PENDING, MARK_COMPLETE, COMPLETE }
enum Receipt { UNKNOWN, VERIFIED_REMOVED, VERIFIED_NOT_STARTED }
enum MarkerRead { UNKNOWN, CONFIRMED_ABSENT, FOUND }
const PENDING_MARKER := "w1-delete-pending-v1"
const COMPLETE_MARKER := "w1-delete-complete-v1"

var _state := State.UNCERTAIN
var _epoch := 0
var _signed_in := false
var _needs_dispatch := false

func state() -> State:
	return _state

func session_epoch() -> int:
	return _epoch

func can_start_progress_or_guest() -> bool:
	return _state == State.READY

func restore(raw_marker: String, read_result: MarkerRead = MarkerRead.UNKNOWN) -> void:
	# The mock caller must explicitly distinguish absence from empty/unreadable bytes.
	_epoch += 1
	_signed_in = false
	_needs_dispatch = false
	_state = State.UNCERTAIN
	if read_result == MarkerRead.CONFIRMED_ABSENT and raw_marker.is_empty():
		_state = State.READY
	elif read_result == MarkerRead.FOUND and raw_marker == COMPLETE_MARKER:
		_state = State.COMPLETE

func bind_verified_session() -> int:
	if _state in [State.PURGE_PENDING, State.MARK_COMPLETE, State.COMPLETE]:
		return 0
	_epoch += 1
	_signed_in = true
	if _state in [State.MARK_PENDING, State.PENDING]:
		_state = State.UNCERTAIN
	_needs_dispatch = false
	return _epoch

func begin_confirmation(epoch_id: int, confirm: bool) -> String:
	if not _verified(epoch_id) or not confirm or _state != State.READY:
		return ""
	_state = State.MARK_PENDING
	_needs_dispatch = true
	return PENDING_MARKER

func pending_marker_written(epoch_id: int, marker: String) -> bool:
	if not _verified(epoch_id) or _state != State.MARK_PENDING or marker != PENDING_MARKER or not _needs_dispatch:
		return false
	_needs_dispatch = false
	_state = State.PENDING
	return true

func clear_verified_session() -> void:
	_signed_in = false
	_epoch += 1
	_needs_dispatch = false
	if _state in [State.MARK_PENDING, State.PENDING]:
		_state = State.UNCERTAIN

func note_unknown(epoch_id: int) -> bool:
	if not _verified(epoch_id) or _state != State.PENDING:
		return false
	_state = State.UNCERTAIN
	return true

func observe_receipt(epoch_id: int, same_original_principal_verified: bool, receipt: Receipt) -> bool:
	# A new current login is insufficient; the client needs a trusted witness
	# for the original signed-in deletion scope. Lack of a profile is not proof.
	if not _verified(epoch_id) or not same_original_principal_verified or _state not in [State.PENDING, State.UNCERTAIN]:
		return false
	if receipt != Receipt.VERIFIED_REMOVED:
		# No automatic retry even if a dry-run status says no request was seen.
		# An explicit recovery contract must settle failure after uncertain send.
		_state = State.UNCERTAIN
		return false
	_state = State.PURGE_PENDING
	return true

func local_purge_verified() -> String:
	if _state != State.PURGE_PENDING:
		return ""
	_state = State.MARK_COMPLETE
	return COMPLETE_MARKER

func completed_marker_written(marker: String) -> bool:
	if _state != State.MARK_COMPLETE or marker != COMPLETE_MARKER:
		return false
	_state = State.COMPLETE
	_signed_in = false
	_epoch += 1
	return true

func _verified(epoch_id: int) -> bool:
	return OS.is_debug_build() and _signed_in and epoch_id > 0 and epoch_id == _epoch
