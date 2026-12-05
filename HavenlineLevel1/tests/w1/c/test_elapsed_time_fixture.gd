extends SceneTree

const Clock = preload("../../../w1/online/elapsed_time_fixture.gd")
const START := 230000
const END := START + 16 * 3600
var checks := 0
var failures := 0

func _initialize() -> void:
	var fixture := Clock.new()
	check(fixture.shared_decision_time(0) == 0, "no session time")
	check(fixture.bind_verified_session(15), "verified test session")
	check(not fixture.bind_verified_session(15), "same epoch cannot reset authority")
	check(not fixture.observe_server_sample(15, true, false, START), "cached time never admitted")
	check(not fixture.observe_server_sample(15, false, true, START), "unverified time denied")
	check(fixture.observe_server_sample(15, true, true, START), "trusted fresh sample")
	check(fixture.shared_decision_time(15) == START, "one decision timestamp")
	check(not fixture.pin_accepted_checkpoint(15, START + 1), "future accepted checkpoint denied")
	check(fixture.pin_accepted_checkpoint(15, START), "pin trusted checkpoint")
	check(not fixture.pin_accepted_checkpoint(15, START - 1), "checkpoint rewind denied")
	check(fixture.bind_verified_session(16) and fixture.shared_decision_time(16) == 0, "reauth clears fresh time only")
	check(not fixture.observe_server_sample(16, true, true, START - 1), "high water survives verified reentry")
	check(fixture.observe_server_sample(16, true, true, END), "fresh reentry time")
	check(not fixture.observe_server_sample(15, true, true, END + 1) and fixture.shared_decision_time(16) == END, "foreign sample cannot move clock or invalidate current authority")
	check(fixture.offline_receipt(16, false, "first", START, 21, {}).is_empty(), "signed-in verified reentry required")
	check(fixture.offline_receipt(16, true, "first", START + 1, 21, {}).is_empty(), "client cannot change start anchor")
	check(fixture.offline_receipt(16, true, "first", START, 10, {}).is_empty(), "L10 is not eligible")
	var result := fixture.offline_receipt(16, true, "first", START, 20, vault(20, Clock.FINAL_VAULT_ID, START))
	check(result.get("eligible_seconds") == Clock.BASE_CAP and result.get("end") == END, "L20 stays capped to 8h; full interval closes")
	check(fixture.shared_decision_time(16) == 0, "new authoritative decision sample required after write")
	result.eligible_seconds = 999
	var replay := fixture.offline_receipt(16, true, "first", START, 20, {})
	check(replay.get("replayed") and replay.get("eligible_seconds") == Clock.BASE_CAP, "immutable exact interval replay")
	check(fixture.offline_receipt(16, true, "first", START, 21, {}).is_empty(), "same ID with changed parameters rejected")
	check(fixture.offline_receipt(16, true, "first", START + 1, 20, {}).is_empty(), "same ID with changed start rejected")
	check(fixture.observe_server_sample(16, true, true, END + 1), "new decision sample")
	check(fixture.offline_receipt(16, true, "tail", START + Clock.BASE_CAP, 21, {}).is_empty(), "discarded tail cannot be reclaimed")
	check(fixture.offline_receipt(16, true, "second", END, 21, {}).get("eligible_seconds") == 1, "adjacent short interval is conserved")
	check(scenario(11, {}, END) == Clock.BASE_CAP, "L11 base cap")
	check(scenario(21, vault(21, "storehouse_upgrade_step1", START), END) == Clock.BASE_CAP, "first vault step does not raise cap")
	for bad_item: Variant in [[], {}, true, 21, null]:
		var malformed := vault(21, Clock.FINAL_VAULT_ID, START)
		malformed.item = bad_item
		check(scenario(21, malformed, END) == Clock.BASE_CAP, "malformed vault ID never unlocks 12h: " + type_string(typeof(bad_item)))
	check(scenario(21, vault(21, Clock.FINAL_VAULT_ID, START + 1), END) == Clock.BASE_CAP, "no retroactive cap after departure")
	var unverified := vault(21, Clock.FINAL_VAULT_ID, START)
	unverified.verified = false
	check(scenario(21, unverified, END) == Clock.BASE_CAP, "local fixture-like ownership without trust denied")
	check(scenario(21, vault(21, Clock.FINAL_VAULT_ID, START), END) == Clock.FINAL_VAULT_CAP, "verified final L21 vault raises cap to 12h")
	check(scenario(21, vault(21, Clock.FINAL_VAULT_ID, START), START) == -1, "zero elapsed denied")
	check(scenario(21, {}, START - 1) == -1, "negative elapsed denied")
	check(scenario(51, {}, END) == -1, "unapproved World 1 level denied")
	var expired := Clock.new()
	expired.bind_verified_session(1)
	expired.observe_server_sample(1, true, true, START)
	expired.pin_accepted_checkpoint(1, START)
	expired.observe_server_sample(1, true, true, END)
	check(not expired.observe_server_sample(1, true, true, END - 1) and expired.shared_decision_time(1) == 0, "regressed same-session sample clears readiness")
	check(expired.offline_receipt(1, true, "old", START, 11, {}).is_empty(), "older cached authority cannot be reused")
	check(not expired.observe_server_sample(1, true, true, Clock.MAX_SAFE_SECONDS + 1), "impossible timestamp denied")
	print("W1 C ELAPSED TIME: %s (%d/%d checks; fixture only, no offline grant)" % ["PASS" if failures == 0 else "FAIL", checks - failures, checks])
	quit(int(failures > 0))

func vault(level: int, item: String, accepted_time: int) -> Dictionary:
	return {"verified": true, "level": level, "item": item, "accepted_time": accepted_time}

func scenario(level: int, proof: Dictionary, end: int) -> int:
	var fixture := Clock.new()
	fixture.bind_verified_session(1)
	fixture.observe_server_sample(1, true, true, START)
	fixture.pin_accepted_checkpoint(1, START)
	fixture.observe_server_sample(1, true, true, end)
	return fixture.offline_receipt(1, true, "test", START, level, proof).get("eligible_seconds", -1)

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)
