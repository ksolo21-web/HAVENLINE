extends SceneTree
## Audit issue 7 (survivor): a bought survivor must start helping on the first frame.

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

func _helping(phase: String) -> bool:
	# Nearby useful work, not idle rescue wait and not a long disappearing outbound.
	var help := ["assist_plot", "foraging", "to_cooker", "carry", "feeding", "hauling", "to_shelf", "fetch", "working", "to_machine", "deposit"]
	return phase in help or phase.begins_with("assist") or phase.begins_with("haul") or phase.begins_with("feed") or phase.begins_with("carry")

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
	var survivor = field.survivor if "survivor" in field else null
	_assert("survivor director exists", survivor != null)
	if survivor == null:
		await Harness.close_field(self, field)
		Harness.finish(self, "issue07_survivor_first_frame", checks, ["survivor director exists", "survivor purchase completes in one payment", "survivor is not left in waiting_rescue on the first frame", "survivor starts a nearby help task on the first frame (not a long outbound to a far pine)", "survivor is still not waiting_rescue on the following frame"])
		return

	var plot_id := String(field.Progress.SURVIVOR) if "SURVIVOR" in field.Progress else "survivor_plot"
	_assert("survivor plot is offered", field.inventory.offer_open(plot_id) or not field.inventory.complete(plot_id))
	# Pay from an outside edge and stay put, as the playtest list requires.
	if field.camp_layout and field.camp_layout.has_method("center"):
		var pad: Vector2 = field.camp_layout.center(plot_id)
		Harness.aim(field, Vector3(pad.x, 0, pad.y) + Vector3(1.1, 0, 1.1), 0.0)
	var paid := Harness.fund(field, plot_id)
	_assert("survivor purchase completes in one payment", paid and not field.persist_blocked)

	# First process/physics tick after payment — do not walk the player closer.
	if survivor.has_method("_physics_process"):
		survivor._physics_process(1.0 / 60.0)
	elif field.has_method("_physics_process"):
		field._physics_process(1.0 / 60.0)
	var phase := String(survivor.phase)
	print("SURVIVOR_FIRST_FRAME phase=", phase, " paid=", paid, " pos=", survivor.actor.global_position if "actor" in survivor else Vector3.ZERO)
	_assert("survivor is not left in waiting_rescue on the first frame", phase != "waiting_rescue")
	_assert("survivor starts a nearby help task on the first frame (not a long outbound to a far pine)", _helping(phase) and phase != "to_tree" and phase != "first_walk")

	# One more rendered tick should still show help, not a late revert to waiting.
	await Harness.wait_physics(self, 1)
	var phase2 := String(survivor.phase)
	print("SURVIVOR_NEXT_FRAME phase=", phase2)
	_assert("survivor is still not waiting_rescue on the following frame", phase2 != "waiting_rescue")

	await Harness.close_field(self, field)
	Harness.finish(self, "issue07_survivor_first_frame", checks, ["survivor director exists", "survivor purchase completes in one payment", "survivor is not left in waiting_rescue on the first frame", "survivor starts a nearby help task on the first frame (not a long outbound to a far pine)", "survivor is still not waiting_rescue on the following frame"])
