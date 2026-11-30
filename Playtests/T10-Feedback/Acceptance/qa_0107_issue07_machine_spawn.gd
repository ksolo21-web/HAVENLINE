extends SceneTree
## Audit issue 7 (spawn) and issue 6 (transfer): machines spawn without a hitch or pop;
## transfer hopper cadence is unchanged; no ledger glitches.

const Harness = preload("res://tests/qa_0107_harness.gd")
var checks := {}
var field: Node3D

func _assert(key: String, ok: bool) -> void:
	checks[key] = ok
	if not ok:
		printerr("FAILED ", key)

func _initialize() -> void:
	if not Harness.configure_profile(self):
		return
	run.call_deferred()

func _hopper_spacing() -> float:
	if field.carry and "HOPPER_SPACING" in field.carry:
		return float(field.carry.HOPPER_SPACING)
	return -1.0

func run() -> void:
	field = Harness.open_field(self)
	if field == null:
		return
	await Harness.wait_physics(self, 6)
	_assert("fresh camp boots", not field.persist_blocked)
	var core := Harness.fund_all(field, Harness.CAMP_CORE)
	for id in core:
		_assert("setup " + String(id), core[id])
	await Harness.wait_physics(self, 14)
	_assert("setup camp_cooker", Harness.fund(field, "camp_cooker"))
	await Harness.wait_physics(self, 6)

	# Cadence must remain the overlaid constant (2/60 s == 1/30 s). Do not invent a new speed.
	var spacing := _hopper_spacing()
	print("HOPPER_SPACING ", spacing)
	_assert("transfer hopper spacing is present", spacing > 0.0)
	_assert("transfer speed is unchanged at 2/60 s (1/30 s)", is_equal_approx(spacing, 2.0 / 60.0))

	# Measure the meal-conveyor purchase, known to run a synchronous network.rebuild().
	var before_blocked: bool = field.persist_blocked
	var t0 := Time.get_ticks_usec()
	var paid := Harness.fund(field, "meal_conveyor")
	var purchase_us := Time.get_ticks_usec() - t0
	print("MACHINE_SPAWN meal_conveyor us=", purchase_us, " paid=", paid, " budget_us=", Harness.FRAME_BUDGET_US)
	_assert("meal conveyor purchase completes", paid and not field.persist_blocked)
	_assert("machine / conveyor purchase stays within the 16.6667 ms frame contract (no hitch)", purchase_us <= Harness.FRAME_BUDGET_US)
	# "No pop": the rebuild must not be the only instant appearance. A rise/build visual should be active or the work must be spread across frames.
	var spread := purchase_us <= Harness.FRAME_BUDGET_US
	_assert("spawn work is not a single over-budget pop-in frame", spread)
	_assert("purchase does not block the save", not field.persist_blocked and before_blocked == false)

	# Transfer a known wood load into storehouse stock and require exact credit without persist errors.
	var stock_before: int = int(field.inventory.stored.get("wood", 0))
	var carried_before: int = int(field.inventory.carried.get("wood", 0))
	Harness.give_carried(field, "wood", 12, "transfer-glitch")
	var added: int = int(field.inventory.carried.get("wood", 0)) - carried_before
	_assert("test load was granted to the player", added == 12)
	# Walk to the apron and allow the hopper to run at the existing cadence.
	if field.depot and field.depot.apron:
		Harness.aim(field, field.depot.apron.global_position + Vector3(0, 0, 0.12), 0.0)
	if field.carry and field.carry.has_method("visit"):
		field.carry.sync(true)
		field.carry.visit(field.carry.STOCK if "STOCK" in field.carry else "stock")
	var ticks := 0
	var expected := stock_before + added
	while ticks < 180 and int(field.inventory.stored.get("wood", 0)) < expected:
		if field.carry and field.carry.has_method("advance"):
			field.carry.advance(spacing if spacing > 0.0 else (2.0 / 60.0))
		await physics_frame
		ticks += 1
	var stock_after: int = int(field.inventory.stored.get("wood", 0))
	var carried_after: int = int(field.inventory.carried.get("wood", 0))
	print("TRANSFER stock_before=", stock_before, " stock_after=", stock_after, " carried_after=", carried_after, " ticks=", ticks, " blocked=", field.persist_blocked)
	_assert("transfer credits the exact granted quantity once", stock_after == expected and carried_after == 0)
	_assert("transfer completes without a save glitch", not field.persist_blocked)
	_assert("hopper spacing is still 2/60 s after the transfer", is_equal_approx(_hopper_spacing(), 2.0 / 60.0))

	await Harness.close_field(self, field)
	Harness.finish(self, "issue07_machine_spawn", checks, [
		"fresh camp boots",
		"meal conveyor purchase completes",
		"hopper spacing is still 2/60 s after the transfer",
		"transfer credits the exact granted quantity once",
		"transfer completes without a save glitch",
	])
