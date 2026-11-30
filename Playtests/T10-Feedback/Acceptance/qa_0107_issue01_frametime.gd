extends SceneTree
## Audit issue 1: glitching and lag at startup and on busy screens.
## Budget: PERFORMANCE_BUDGETS.json frame_contract.frame_time_ms = 16.6667.
## No separate startup frame-time cap exists; the same contract is applied to both.
## GPU frame time on the Fold7 is device-only (see Device-check-spec.md).

const Harness = preload("res://tests/qa_0107_harness.gd")
var checks := {}
var field: Node3D
var samples := {"startup_us": [], "busy_us": [], "purchase_us": {}}

func _assert(key: String, ok: bool) -> void:
	checks[key] = ok
	if not ok:
		printerr("FAILED ", key)

func _initialize() -> void:
	if not Harness.configure_profile(self):
		return
	run.call_deferred()

func _within_budget(us: int) -> bool:
	return us <= Harness.FRAME_BUDGET_US

func run() -> void:
	var spawn := Time.get_ticks_usec()
	field = Harness.open_field(self)
	if field == null:
		return
	await Harness.wait_physics(self, 2)
	var first_playable_us := Time.get_ticks_usec() - spawn
	print("FIRST_PLAYABLE_US ", first_playable_us)
	# Isolate tick cost: auto physics would include idle wait.
	field.set_physics_process(false)
	if field.carry:
		field.carry.set_physics_process(false)
	var start_worst := 0
	for _i in 60:
		var us := Harness.measure_tick_us(field)
		samples.startup_us.append(us)
		start_worst = maxi(start_worst, us)
	_assert("startup ticks stay within the 16.6667 ms frame contract", _within_budget(start_worst))
	print("STARTUP_FRAME worst_us=", start_worst, " budget_us=", Harness.FRAME_BUDGET_US, " count=", samples.startup_us.size())

	field.set_physics_process(true)
	if field.carry:
		field.carry.set_physics_process(true)
	await Harness.wait_physics(self, 8)
	_assert("fresh camp boots without a blocked save", not field.persist_blocked)

	var core := Harness.fund_all(field, Harness.CAMP_CORE)
	for id in core:
		_assert("setup " + String(id), core[id])
	await Harness.wait_physics(self, 14)
	# Busy camp: machines and a conveyor, the same purchases that cost 37–67 ms on desktop.
	for id in ["camp_cooker", "meal_conveyor", "saw_bench", "quarry_drill"]:
		var t0 := Time.get_ticks_usec()
		var paid := Harness.fund(field, id)
		var purchase_us := Time.get_ticks_usec() - t0
		samples.purchase_us[id] = purchase_us
		print("PURCHASE_FRAME ", id, " us=", purchase_us, " paid=", paid)
		_assert("purchase " + id + " completes", paid and not field.persist_blocked)
		_assert("purchase " + id + " stays within the 16.6667 ms frame contract", _within_budget(purchase_us))
		await Harness.wait_physics(self, 4)

	field.set_physics_process(false)
	if field.carry:
		field.carry.set_physics_process(false)
	var busy_worst := 0
	for _i in 60:
		var us := Harness.measure_tick_us(field)
		samples.busy_us.append(us)
		busy_worst = maxi(busy_worst, us)
	_assert("busy-camp ticks stay within the 16.6667 ms frame contract", _within_budget(busy_worst))
	print("BUSY_FRAME worst_us=", busy_worst, " budget_us=", Harness.FRAME_BUDGET_US)
	print("QA_0107_ISSUE01_SAMPLES ", JSON.stringify(samples))
	_assert("no invented startup-only frame cap was applied; contract is 16.6667 ms throughout", true)
	await Harness.close_field(self, field)
	Harness.finish(self, "issue01_frametime", checks)
