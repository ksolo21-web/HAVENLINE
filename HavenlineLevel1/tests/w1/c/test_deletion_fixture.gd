extends SceneTree

const Model = preload("../../../w1/online/deletion_fixture.gd")
const State = Model.State
const Receipt = Model.Receipt
const MarkerRead = Model.MarkerRead
var checked := 0
var failures := 0

func _initialize() -> void:
	var model := Model.new()
	check(not model.can_start_progress_or_guest(), "unread boot cannot start a profile")
	model.restore("", MarkerRead.CONFIRMED_ABSENT)
	check(model.begin_confirmation(1, true).is_empty(), "signed-in session required")
	var epoch: int = model.bind_verified_session()
	check(model.begin_confirmation(epoch, false).is_empty(), "explicit confirmation required")
	check(model.begin_confirmation(epoch + 1, true).is_empty(), "correct epoch required")
	check(model.begin_confirmation(epoch, true) == Model.PENDING_MARKER, "intent creates pending marker only")
	check(not model.can_start_progress_or_guest() and model.state() == State.MARK_PENDING, "freeze immediately")
	check(not model.pending_marker_written(epoch, Model.COMPLETE_MARKER), "must witness correct durable marker")
	check(model.local_purge_verified().is_empty(), "no purge before server receipt")
	check(model.pending_marker_written(epoch, Model.PENDING_MARKER), "exact marker arms one mock dispatch")
	check(not model.pending_marker_written(epoch, Model.PENDING_MARKER), "no second dispatch")
	check(model.note_unknown(epoch) and model.state() == State.UNCERTAIN, "ambiguous response held")
	check(not model.observe_receipt(epoch, true, Receipt.VERIFIED_NOT_STARTED) and model.state() == State.UNCERTAIN, "ambiguity cannot restart account")
	check(not model.observe_receipt(epoch, false, Receipt.VERIFIED_REMOVED), "proof must bind original principal")
	model.clear_verified_session()
	var next_epoch: int = model.bind_verified_session()
	check(not model.observe_receipt(epoch, true, Receipt.VERIFIED_REMOVED), "old session cannot settle pending request")
	check(model.begin_confirmation(next_epoch, true).is_empty(), "no new deletion while uncertain")
	check(model.observe_receipt(next_epoch, true, Receipt.VERIFIED_REMOVED), "trusted same-principal receipt admits purge")
	check(not model.can_start_progress_or_guest() and model.state() == State.PURGE_PENDING, "keep lock until local purge and marker")
	check(model.bind_verified_session() == 0, "cannot bind a different account during local purge")
	check(model.local_purge_verified() == Model.COMPLETE_MARKER, "purge witness produces identifier-free latch")
	check(not model.completed_marker_written(Model.PENDING_MARKER), "wrong completion latch rejected")
	check(model.completed_marker_written(Model.COMPLETE_MARKER), "completion latch does not create a guest")
	model.restore(Model.PENDING_MARKER, MarkerRead.FOUND)
	check(model.state() == State.UNCERTAIN and not model.can_start_progress_or_guest(), "pending crash restores read-only hold")
	model.restore("future-incompatible", MarkerRead.FOUND)
	check(model.state() == State.UNCERTAIN and not model.can_start_progress_or_guest(), "malformed marker fails closed")
	model.restore(Model.COMPLETE_MARKER, MarkerRead.FOUND)
	check(model.state() == State.COMPLETE and not model.can_start_progress_or_guest(), "verified completed deletion survives boot")
	model.restore("")
	check(model.state() == State.UNCERTAIN and not model.can_start_progress_or_guest(), "ambiguous empty read cannot start a profile")
	model.restore("", MarkerRead.FOUND)
	check(model.state() == State.UNCERTAIN and not model.can_start_progress_or_guest(), "empty existing marker cannot start a profile")
	model.restore(Model.COMPLETE_MARKER, MarkerRead.UNKNOWN)
	check(model.state() == State.UNCERTAIN, "unconfirmed marker bytes cannot finish recovery")
	model.restore(Model.PENDING_MARKER, MarkerRead.CONFIRMED_ABSENT)
	check(model.state() == State.UNCERTAIN, "contradictory evidence stays held")
	model.restore("", MarkerRead.CONFIRMED_ABSENT)
	check(model.state() == State.READY and model.can_start_progress_or_guest(), "verified absence preserves normal first boot")
	print("W1 C DELETION: %s (%d/%d checks; fixture only, no deletion)" % ["PASS" if failures == 0 else "FAIL", checked - failures, checked])
	quit(int(failures > 0))

func check(condition: bool, label: String) -> void:
	checked += 1
	if not condition:
		failures += 1
		push_error(label)
