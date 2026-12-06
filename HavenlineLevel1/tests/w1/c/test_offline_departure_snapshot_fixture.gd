extends SceneTree
## Test-only lifecycle harness. Accepted snapshots are synthetic trusted inputs.
## This does not provide a server clock, network API, wallet, or durable grants.
const Clock = preload("res://w1/online/elapsed_time_fixture.gd")
const EPOCH := 1
const LEVEL := 21
const DEPART := 100_000
const RETURN := DEPART + 16 * 3600

class Harness:
	var clock = Clock.new()
	var away := {}
	var closed := {}

	func _init() -> void:
		clock.bind_verified_session(EPOCH)

	func accepted_away(id: String, seconds: int, revision: int, vault: Dictionary) -> bool:
		if id.is_empty() or not away.is_empty() or closed.has(id):
			return false
		if not clock.observe_server_sample(EPOCH, true, true, seconds):
			return false
		if not clock.pin_accepted_checkpoint(EPOCH, seconds):
			return false
		away = {"id": id, "start": seconds, "revision": revision, "vault": vault.duplicate(true)}
		return true

	func refresh(id: String, start: int, seconds: int) -> Dictionary:
		if not clock.observe_server_sample(EPOCH, true, true, seconds):
			return {}
		if closed.has(id):
			return clock.offline_receipt(EPOCH, true, id, start, LEVEL, {})
		if away.is_empty() or id != away.id or start != away.start:
			return {}
		var result: Dictionary = clock.offline_receipt(EPOCH, true, id, start, LEVEL, away.vault)
		if not result.is_empty():
			closed[id] = away.revision
			away = {}
		return result

var checks := 0
var faults := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		faults += 1
		printerr(label)

func _initialize() -> void:
	var receipt := {"item": Clock.FINAL_VAULT_ID, "level": LEVEL,
		"verified": true, "accepted_time": DEPART}
	var owned_before := Harness.new()
	var purchased_later := Harness.new()
	var current_receipt := {}
	check(owned_before.accepted_away("owned", DEPART, 42, receipt), "vault in accepted revision 42")
	check(purchased_later.accepted_away("later", DEPART, 41, current_receipt), "no vault in accepted revision 41")
	check(not purchased_later.accepted_away("later", DEPART, 42, receipt),
		"later accepted state cannot re-acknowledge an already open interval")
	current_receipt.merge(receipt)
	receipt.verified = false
	check(owned_before.away.revision == 42 and purchased_later.away.revision == 41,
		"departure revisions remain distinct")
	check(owned_before.refresh("owned", DEPART, RETURN).get("eligible_seconds") == 43200,
		"vault at departure pins 12 hours despite later mutation")
	var first := purchased_later.refresh("later", DEPART, RETURN)
	check(first.get("eligible_seconds") == 28800, "same-second later vault cannot raise 8-hour cap")
	check(first.get("end") == RETURN and purchased_later.closed.get("later") == 41, "closes whole window")
	check(purchased_later.refresh("made-up", RETURN, RETURN + 10).is_empty(),
		"second foreground refresh grants no adjacent interval")
	check(purchased_later.refresh("later", DEPART + 1, RETURN + 10).is_empty(),
		"replay with changed departure denied")
	var expected := first.duplicate(true)
	expected.replayed = true
	check(purchased_later.refresh("later", DEPART, RETURN + 10) == expected,
		"exact retry preserves original end and quantity")
	check(not purchased_later.accepted_away("later", RETURN + 10, 43, current_receipt),
		"closed interval cannot open again")
	check(purchased_later.accepted_away("new-away", RETURN + 10, 43, current_receipt),
		"new acknowledged departure can open a separate interval")
	check(purchased_later.refresh("new-away", RETURN + 10, RETURN + 20).get("eligible_seconds") == 10,
		"separate acknowledged interval earns only its own elapsed seconds")
	print("OFFLINE DEPARTURE LIFECYCLE %d/%d" % [checks - faults, checks])
	quit(1 if faults else 0)
