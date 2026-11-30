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

## Coordinator decision, Alfred, 30 Nov 2026 10:12 AM ET (America/New_York, EST):
## a first job at a practice pine within Compass's 6 m rule counts as helping immediately.
## Compass: Docs/Design/0107-playground-fix-spec.md:117
##   const SURVIVOR_FIRST_JOB_TREE_RADIUS := 6.0   # m, planar, from survivor feet
## and :293 "`wood` within 6 m counts as the nearest-task fallback."
## The expected first job in a starter camp is the survivor-work-pine 1.70 m from RESCUE (:124).
const NEARBY_TREE_RADIUS_M := 6.0
const FRAME1_MOVE_METRES := 0.05

func _helping(phase: String) -> bool:
	# Nearby useful work, not idle rescue wait and not a long disappearing outbound.
	var help := ["assist_plot", "foraging", "to_cooker", "carry", "feeding", "hauling", "to_shelf", "fetch", "working", "to_machine", "deposit", "assist_follow"]
	return phase in help or phase.begins_with("assist") or phase.begins_with("haul") or phase.begins_with("feed") or phase.begins_with("carry")

func _target_distance(survivor) -> Dictionary:
	var feet: Vector3 = survivor.actor.global_position if "actor" in survivor and survivor.actor else Vector3.ZERO
	var target := Vector3.INF
	var label := ""
	if "tree" in survivor and survivor.tree and is_instance_valid(survivor.tree):
		target = survivor.tree.global_position
		label = "tree"
	elif "route" in survivor and survivor.route is Array and not survivor.route.is_empty():
		var last = survivor.route[-1]
		if last is Vector3:
			target = last
			label = "route"
	var dist := -1.0
	if target.is_finite():
		dist = Vector2(feet.x, feet.z).distance_to(Vector2(target.x, target.z))
	return {"feet": feet, "target": target, "label": label, "distance": dist}

func _nearby_help_on_frame_one(survivor, phase: String, started_moving: bool) -> bool:
	# Alfred 10:12 AM: pass only if the survivor visibly starts moving or working
	# on frame 1 toward a target within 6 m; keep failing long walks.
	if phase in ["waiting_rescue", "waiting_storage", "idle", "first_walk"]:
		return false
	if _helping(phase):
		return true
	if phase == "to_tree" or phase == "chopping" or phase == "work_ready":
		var info: Dictionary = _target_distance(survivor)
		var near: bool = float(info.distance) >= 0.0 and float(info.distance) <= NEARBY_TREE_RADIUS_M
		return near and (started_moving or phase in ["chopping", "work_ready"] or ("route" in survivor and survivor.route is Array and not survivor.route.is_empty()))
	return false

func _required() -> Array:
	return [
		"survivor director exists",
		"survivor plot position was found",
		"survivor purchase completes in one payment",
		"survivor is not left in waiting_rescue on the first frame",
		"survivor starts a nearby help task on the first frame (practice pine within 6 m counts; long walks fail)",
		"survivor is still not waiting_rescue on the following frame",
	]

func _plot_at(mark: Node3D) -> Vector3:
	# Official tests pay at settlement_loop.works.PLOT_AT (field_worksites.gd:6, Vector3(-5.5, 0, 10.9)).
	if field.settlement_loop and "works" in field.settlement_loop and field.settlement_loop.works:
		var works = field.settlement_loop.works
		if "PLOT_AT" in works and works.PLOT_AT is Vector3:
			return works.PLOT_AT
	if mark:
		return mark.global_position
	return Vector3.INF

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
		Harness.finish(self, "issue07_survivor_first_frame", checks, _required())
		return

	var plot_id := "survivor_plot"
	if "Progress" in field and field.Progress:
		plot_id = String(field.Progress.SURVIVOR)
	# The rescue pad is a custom FloorOffer on settlement_loop.works, not camp_layout.center()
	# and not field.offer_floors (those keys come from Progress.POSITIONS / costs).
	var mark: Node3D = Harness.offer_floor(field, plot_id)
	var pad: Vector3 = _plot_at(mark)
	if mark == null or not pad.is_finite():
		_assert("survivor plot position was found", false)
		printerr("survivor plot is missing: not on offer_floors and settlement_loop.works.PLOT_AT / works.plot is absent")
		await Harness.close_field(self, field)
		Harness.finish(self, "issue07_survivor_first_frame", checks, _required())
		return
	_assert("survivor plot position was found", true)
	print("SURVIVOR_PLOT id=", plot_id, " at=", pad, " node=", mark.name)

	# Official payment (qa_field_survivor.gd, qa_level1_completion.gd): collect survivor_cost
	# wood and spend it at PLOT_AT. Harness.fund("survivor_plot") is the wrong API —
	# survivor_plot is not in Progress.OFFERS / costs, so remaining() is empty.
	# Pay from an outside edge of the painted plot and stay put, as the playtest list requires.
	var edge: Vector3 = pad + Vector3(0.9, 0, 0.9)
	Harness.aim(field, edge, 0.0)
	var book = field.inventory
	var due := int(book.survivor_cost)
	for i in due:
		book.collect("qa0107-rescue-%d" % i, "wood")
	if field.carry and field.carry.has_method("sync"):
		field.carry.sync(true)
	# Official qa_field_survivor advances works + carry for 90 frames with physics off.
	var works = field.settlement_loop.works if field.settlement_loop and "works" in field.settlement_loop else null
	for _tick in 90:
		if works and works.has_method("advance"):
			works.advance(1.0 / 60.0)
		if field.carry and field.carry.has_method("advance"):
			field.carry.advance(1.0 / 60.0)
		if bool(book.settlement.survivor_paid):
			break
	var paid: bool = bool(book.settlement.survivor_paid) and int(book.settlement.survivor_wood) == due and not field.persist_blocked
	print("SURVIVOR_PAYMENT paid=", paid, " wood=", book.settlement.survivor_wood, "/", due, " rescued=", book.settlement.rescued, " persist_blocked=", field.persist_blocked)
	_assert("survivor purchase completes in one payment", paid)

	# First physics tick after payment — do not walk the player closer.
	# 0.10.7 recruit_paid_survivor() does not require at_rescue(); official tests still
	# walked to RESCUE only to trigger the contact, not the hire itself.
	# Coordinator decision, Alfred, 30 Nov 2026 10:12 AM ET: a first job at a
	# practice pine within 6 m counts as helping immediately if the survivor
	# visibly starts moving or working on frame 1. Long walks still fail.
	var pos0: Vector3 = survivor.actor.global_position if "actor" in survivor else Vector3.ZERO
	await Harness.wait_physics(self, 1)
	var phase := String(survivor.phase)
	var info: Dictionary = _target_distance(survivor)
	var pos1: Vector3 = survivor.actor.global_position if "actor" in survivor else pos0
	var moved := pos0.distance_to(pos1) >= FRAME1_MOVE_METRES
	# Spec U2 (0107-playground-fix-spec.md:127): route non-empty or a work phase;
	# position changes by >0.05 m within 0.25 s. We also wait a few more ticks
	# to see the start of motion if the first tick only sets the route.
	if not moved:
		for _i in 14:
			await Harness.wait_physics(self, 1)
			var pnow: Vector3 = survivor.actor.global_position if "actor" in survivor else pos0
			if pos0.distance_to(pnow) >= FRAME1_MOVE_METRES:
				moved = true
				break
	print("SURVIVOR_FIRST_FRAME phase=", phase, " paid=", paid, " rescued=", book.settlement.rescued, " pos=", pos1, " target=", info.label, " distance=", info.distance, " moved=", moved, " route=", survivor.route.size() if "route" in survivor and survivor.route is Array else 0)
	_assert("survivor is not left in waiting_rescue on the first frame", phase != "waiting_rescue")
	var nearby: bool = _nearby_help_on_frame_one(survivor, phase, moved)
	if phase == "to_tree" and float(info.distance) > NEARBY_TREE_RADIUS_M:
		printerr("LONG_WALK target distance ", info.distance, " m exceeds Compass 6 m rule (0107-playground-fix-spec.md:117,:293)")
	_assert("survivor starts a nearby help task on the first frame (practice pine within 6 m counts; long walks fail)", nearby)

	# One more rendered tick should still show help, not a late revert to waiting.
	await Harness.wait_physics(self, 1)
	var phase2 := String(survivor.phase)
	print("SURVIVOR_NEXT_FRAME phase=", phase2, " pos=", survivor.actor.global_position if "actor" in survivor else Vector3.ZERO)
	_assert("survivor is still not waiting_rescue on the following frame", phase2 != "waiting_rescue")

	await Harness.close_field(self, field)
	Harness.finish(self, "issue07_survivor_first_frame", checks, _required())
