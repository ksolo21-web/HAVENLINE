extends SceneTree
## Audit issue 1: glitching and lag at startup and on busy screens.
## Busy screens and steady play: PERFORMANCE_BUDGETS.json frame_contract.frame_time_ms = 16.6667.
## Startup: a loading screen is allowed. Once the player can move, no single frame
## may take over 50 ms. That 50 ms cap comes from coordinator Alfred, 30 Nov 2026,
## 8:59 AM ET (America/New_York, EST). It is not in PERFORMANCE_BUDGETS.json.
## GPU frame time on the Fold7 is device-only (see Device-check-spec.md).

const Harness = preload("res://tests/qa_0107_harness.gd")
var checks := {}
var field: Node3D
var samples := {"loading_us": [], "after_move_us": [], "busy_us": [], "purchase_us": {}}

func _assert(key: String, ok: bool) -> void:
	checks[key] = ok
	if not ok:
		printerr("FAILED ", key)

func _initialize() -> void:
	if not Harness.configure_profile(self):
		return
	run.call_deferred()

func _within_steady(us: int) -> bool:
	return us <= Harness.FRAME_BUDGET_US

func _within_after_move(us: int) -> bool:
	return us <= Harness.STARTUP_AFTER_MOVE_BUDGET_US

func _player_can_move() -> bool:
	if field == null or not is_instance_valid(field):
		return false
	if "persist_blocked" in field and field.persist_blocked:
		return false
	if not ("actor" in field) or field.actor == null or not is_instance_valid(field.actor):
		return false
	return true

func run() -> void:
	var spawn := Time.get_ticks_usec()
	field = Harness.open_field(self)
	if field == null:
		return
	# Loading screen is allowed: wait until the player can move. Do not fail
	# those frames against 16.6667 ms or 50 ms.
	var loading_worst := 0
	var moved := false
	for _i in 600:
		var tick_us := Time.get_ticks_usec()
		await physics_frame
		var us := Time.get_ticks_usec() - tick_us
		samples.loading_us.append(us)
		loading_worst = maxi(loading_worst, us)
		if _player_can_move():
			moved = true
			break
	var first_playable_us := Time.get_ticks_usec() - spawn
	print("FIRST_PLAYABLE_US ", first_playable_us, " moved=", moved, " loading_worst_us=", loading_worst)
	_assert("player can move after opening (a loading screen is allowed before that)", moved and _player_can_move())

	# Isolate tick cost once movement is possible: no hitch over 50 ms.
	field.set_physics_process(false)
	if field.carry:
		field.carry.set_physics_process(false)
	var after_move_worst := 0
	for _i in 60:
		var us := Harness.measure_tick_us(field)
		samples.after_move_us.append(us)
		after_move_worst = maxi(after_move_worst, us)
	_assert("once the player can move, no startup frame exceeds 50 ms", _within_after_move(after_move_worst))
	print("AFTER_MOVE_FRAME worst_us=", after_move_worst, " budget_us=", Harness.STARTUP_AFTER_MOVE_BUDGET_US, " count=", samples.after_move_us.size())
	_assert("50 ms startup-after-move cap is the coordinator rule, not PERFORMANCE_BUDGETS.json", Harness.STARTUP_AFTER_MOVE_BUDGET_US == 50000)

	field.set_physics_process(true)
	if field.carry:
		field.carry.set_physics_process(true)
	await Harness.wait_physics(self, 8)
	_assert("fresh camp boots without a blocked save", not field.persist_blocked)

	var core := Harness.fund_all(field, Harness.CAMP_CORE)
	for id in core:
		_assert("setup " + String(id), core[id])
	await Harness.wait_physics(self, 14)
	# Busy camp / steady play: the 16.6667 ms contract from PERFORMANCE_BUDGETS.json.
	for id in ["camp_cooker", "meal_conveyor", "saw_bench", "quarry_drill"]:
		var t0 := Time.get_ticks_usec()
		var paid := Harness.fund(field, id)
		var purchase_us := Time.get_ticks_usec() - t0
		samples.purchase_us[id] = purchase_us
		print("PURCHASE_FRAME ", id, " us=", purchase_us, " paid=", paid)
		_assert("purchase " + id + " completes", paid and not field.persist_blocked)
		_assert("purchase " + id + " stays within the 16.6667 ms frame contract", _within_steady(purchase_us))
		await Harness.wait_physics(self, 4)

	field.set_physics_process(false)
	if field.carry:
		field.carry.set_physics_process(false)
	var busy_worst := 0
	for _i in 60:
		var us := Harness.measure_tick_us(field)
		samples.busy_us.append(us)
		busy_worst = maxi(busy_worst, us)
	_assert("busy-camp ticks stay within the 16.6667 ms frame contract", _within_steady(busy_worst))
	print("BUSY_FRAME worst_us=", busy_worst, " budget_us=", Harness.FRAME_BUDGET_US)
	print("QA_0107_ISSUE01_SAMPLES ", JSON.stringify(samples))
	await Harness.close_field(self, field)
	Harness.finish(self, "issue01_frametime", checks, [
		"player can move after opening (a loading screen is allowed before that)",
		"once the player can move, no startup frame exceeds 50 ms",
		"busy-camp ticks stay within the 16.6667 ms frame contract",
	])
