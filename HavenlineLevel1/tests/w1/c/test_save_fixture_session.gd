extends SceneTree

const Session = preload("../../../w1/online/save_fixture_session.gd")
const State = Session.State
const REQUEST := "484564bf-4760-4191-8fb9-55fbb6bec001"
const DEVICE := "484564bf-4760-4191-8fb9-55fbb6bec002"
var checked := 0
var failures := 0

func _initialize() -> void:
	var session := Session.new()
	var epoch := session.begin_session()
	var start := checkpoint(3, 8)
	check(session.state() == State.VERIFYING and session.accepted().is_empty(), "new sessions start closed")
	check(not session.verify_reentry(epoch + 1, true, true, start), "mismatched session callback")
	check(not session.verify_reentry(epoch, false, true, start), "profile required")
	check(not session.verify_reentry(epoch, true, false, start), "integrity required")
	check(not session.verify_reentry(epoch, true, true, {"revision": 3}), "checkpoint shape required")
	check(session.verify_reentry(epoch, true, true, start), "verified checkpoint unlocks draft")
	start.payload.fixture_stock = 99
	check(session.accepted().fixture_stock == 8, "inbound mutation cannot change accepted checkpoint")
	var copy := session.accepted()
	copy.fixture_stock = 100
	check(session.accepted().fixture_stock == 8, "outbound mutation cannot change accepted checkpoint")
	check(session.observe_server_time(epoch, 130), "fresh trusted time")
	check(not session.observe_server_time(epoch, 129) and session.time_high_water() == 130, "monotonic high-water")
	check(not session.observe_server_time(epoch + 1, 131), "foreign time ignored")
	var args := write(3, 10)
	check(session.stage_write(epoch, args, false).is_empty(), "unverified write held")
	check(session.stage_write(epoch, write(2, 10), true).is_empty(), "wrong expected revision")
	var digest := session.stage_write(epoch, args, true)
	check(not digest.is_empty() and session.state() == State.IN_FLIGHT, "write binds exact request")
	check(session.stage_write(epoch, args, true).is_empty(), "cannot double submit")
	args.p_payload.fixture_stock = 80
	check(not session.acknowledge(epoch, digest, State.READY, checkpoint(4, 80)), "caller mutation cannot change submitted bytes")
	check(session.interrupt(epoch, State.OUTAGE) and session.state() == State.UNCERTAIN, "lost write response remains uncertain")
	check(session.stage_write(epoch, args, true).is_empty(), "no new write before reconciliation")
	check(not session.verify_reentry(epoch, true, true, checkpoint(4, 10)), "ordinary reentry cannot clear uncertain save")
	check(not session.reconcile_read(epoch, "other-request", checkpoint(4, 10)), "not revision alone")
	check(not session.reconcile_read(epoch, digest, checkpoint(4, 99)), "different body")
	check(not session.reconcile_read(epoch, digest, checkpoint(5, 10)), "not the next revision")
	check(session.reconcile_read(epoch, digest, checkpoint(4, 10)), "explicit read-only exact receipt witness")
	check(not session.reconcile_read(epoch, digest, checkpoint(4, 10)) and session.revision() == 4, "receipt cannot replay")
	check(session.stage_write(epoch, write(4, 12), true).is_empty(), "a completed request id cannot be reused for different bytes")
	var next := session.stage_write(epoch, write(4, 12, 2), true)
	check(session.acknowledge(epoch, next, State.HELD), "suspicious save held")
	check(session.state() == State.HELD and session.accepted().fixture_stock == 10, "held keeps last good save")
	check(not session.interrupt(epoch, State.PAUSED) and not session.verify_reentry(epoch, true, true, checkpoint(4, 10)), "pause/reentry cannot bypass hold")
	var second := session.begin_session()
	check(second != epoch and session.revision() == -1 and session.time_high_water() == -1 and session.accepted().is_empty(), "switch resets all prior identity state")
	check(not session.acknowledge(epoch, next, State.READY, checkpoint(5, 12)), "late response from prior account rejected")
	check(session.verify_reentry(second, true, true, checkpoint(1, 2)), "second account independent")
	check(session.interrupt(second, State.PAUSED), "pause freezes writes")
	check(not session.verify_reentry(second, true, true, checkpoint(1, 99)), "same revision but different body held")
	check(session.verify_reentry(second, true, true, checkpoint(1, 2)), "verified reentry from pause")
	var third := session.stage_write(second, write(1, 3), true)
	check(session.acknowledge(second, third, State.RATE_LIMITED), "rate limit state distinct")
	check(session.stage_write(second, write(1, 3), true).is_empty(), "no auto-retry during rate limit")
	check(session.verify_reentry(second, true, true, checkpoint(1, 2)), "verified explicit readiness after rate limit fixture")
	var fourth := session.stage_write(second, write(1, 3, 2), true)
	check(session.acknowledge(second, fourth, State.STALE), "stale revision response distinct")
	check(session.verify_reentry(second, true, true, checkpoint(2, 3)), "verified refetch from stale revision")
	session.sign_out()
	check(not session.observe_server_time(second, 200) and session.accepted().is_empty() and session.state() == State.SIGNED_OUT, "signout rejects old work")
	print("W1 C SAVE SESSION: %s (%d/%d checks; fixture only, no transport)" % ["PASS" if failures == 0 else "FAIL", checked - failures, checked])
	quit(int(failures > 0))

func checkpoint(revision: int, stock: int) -> Dictionary:
	return {"revision": revision, "payload": {"fixture_progress": 3, "fixture_stock": stock}}

func write(revision: int, stock: int, variant := 1) -> Dictionary:
	return {
		"p_request_id": REQUEST if variant == 1 else "484564bf-4760-4191-8fb9-55fbb6bec003", "p_expected_revision": revision, "p_schema_version": 18,
		"p_sim_tick": 400, "p_device_id": DEVICE, "p_payload": checkpoint(revision, stock).payload,
	}

func check(condition: bool, label: String) -> void:
	checked += 1
	if not condition:
		failures += 1
		push_error(label)
