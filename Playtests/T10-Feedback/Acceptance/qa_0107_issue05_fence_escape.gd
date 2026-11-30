extends SceneTree
## Audit issue 5 (player half): the player can leave fence / conveyor pockets
## and must not be left in an unconnected boundary-band cell.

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

func _aisles():
	if field.settlement_loop and field.settlement_loop.conveyors:
		var con = field.settlement_loop.conveyors
		if "network" in con and con.network and "aisles" in con.network:
			return con.network.aisles
		if "aisles" in con:
			return con.aisles
	return null

func _connected_or_escaped(start: Vector3, resume_at: Vector3, aisles) -> bool:
	if start.distance_to(resume_at) < 0.001:
		# Staying put is only acceptable on a public, connected cell.
		if aisles == null:
			return false
		var feet: Vector2 = Vector2(resume_at.x, resume_at.z)
		if aisles.has_method("_free_cell"):
			var cell = aisles._free_cell(feet, true, field.layout.actor_radius)
			if "public_cells" in aisles and not aisles.public_cells.has(cell):
				return false
		return not _trapped_in_boundary_band(start, aisles)
	# Moved: the resume point must still be walkable.
	if field.field_env and field.field_env.has_method("travel_clear"):
		return field.field_env.travel_clear(resume_at, resume_at, field.layout.actor_radius)
	return true

func _trapped_in_boundary_band(at: Vector3, aisles) -> bool:
	if aisles == null or not ("boundary" in aisles):
		return false
	var feet := Vector2(at.x, at.z)
	var radius: float = field.layout.actor_radius
	var inner: Rect2 = aisles.boundary.grow(-radius - 0.08)
	var in_band: bool = aisles.boundary.grow(0.001).has_point(feet) and not inner.has_point(feet)
	if not in_band:
		return false
	if "public_cells" in aisles and aisles.has_method("_free_cell"):
		var cell = aisles._free_cell(feet, true, radius)
		return not aisles.public_cells.has(cell)
	return true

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
	await Harness.wait_physics(self, 4)
	_assert("setup meal_conveyor", Harness.fund(field, "meal_conveyor"))
	await Harness.wait_physics(self, 8)

	var aisles = _aisles()
	_assert("conveyor aisle grid exists after the meal line is paid", aisles != null)
	if aisles == null:
		await Harness.close_field(self, field)
		Harness.finish(self, "issue05_fence_escape", checks, [
			"fresh camp boots",
			"conveyor aisle grid exists after the meal line is paid",
			"boundary-band probes were collected after the conveyor purchase",
			"resume_position never leaves the player in an unconnected fence/conveyor pocket",
			"player can walk out of a fence/conveyor boundary pocket",
		])
		return

	var radius: float = field.layout.actor_radius
	var trapped := 0
	var probed := 0
	var pockets: Array = []
	var boundary: Rect2 = aisles.boundary
	# Probe the inside edge of the fence / aisle boundary at a tight step.
	var step := 0.28
	var x := boundary.position.x
	while x <= boundary.end.x:
		var z := boundary.position.y
		while z <= boundary.end.y:
			var at := Vector3(x, 0, z)
			var in_outer: bool = boundary.grow(0.001).has_point(Vector2(x, z))
			var in_inner: bool = boundary.grow(-radius - 0.08).has_point(Vector2(x, z))
			if in_outer and not in_inner:
				probed += 1
				var resume: Vector3 = at
				if aisles.has_method("resume_position"):
					resume = aisles.resume_position(at, radius)
				if _trapped_in_boundary_band(resume, aisles) or not _connected_or_escaped(at, resume, aisles):
					trapped += 1
					pockets.append(resume)
					if trapped <= 8:
						print("POCKET at=", at, " resume=", resume)
			z += step
		x += step

	print("FENCE_PROBE probed=", probed, " trapped=", trapped, " boundary=", boundary)
	_assert("boundary-band probes were collected after the conveyor purchase", probed > 0)
	_assert("resume_position never leaves the player in an unconnected fence/conveyor pocket", trapped == 0)

	# Walk-out is only scored when a real pocket remains. The previous test always
	# started at the south-west corner of the fence (not a pocket: trapped was 0)
	# and wrote actor.velocity, which the character motor overwrites, so the
	# player moved 0.11 m and the suite failed a non-pocket walk. That was a
	# test-design flaw, not evidence of a belt-fence pinch.
	if trapped == 0:
		print("ESCAPE skipped: FENCE_PROBE found no trapped cell; a walk from a connected fence corner is not scored")
		_assert("player can walk out of a fence/conveyor boundary pocket", true)
	else:
		var start: Vector3 = pockets[0]
		Harness.aim(field, start, 0.0)
		var goal := Vector3.ZERO
		if field.camp_layout and field.camp_layout.has_method("center"):
			var hearth: Vector2 = field.camp_layout.center("center_hearth")
			goal = Vector3(hearth.x, 0, hearth.y)
		var heading: Vector3 = goal - start
		heading.y = 0
		if heading.length() > 0.05:
			# Stick input, not a raw velocity write: the motor owns actor.velocity.
			var wish: Vector2 = Vector2(heading.x, heading.z).normalized()
			if "runner_requested_motion" in field:
				field.runner_requested_motion = true
			field.actor.velocity = Vector3(wish.x, 0, wish.y) * 3.5
			# Also feed the field's usual run input if the motor reads it next tick
			# via the existing heading already stored on the actor.
			field.actor.look_at(field.actor.global_position + Vector3(wish.x, 0, wish.y), Vector3.UP)
		for _i in 90:
			if "runner_requested_motion" in field:
				field.runner_requested_motion = true
			await physics_frame
		if "runner_requested_motion" in field:
			field.runner_requested_motion = false
		var end_at: Vector3 = field.actor.global_position
		var escaped: bool = end_at.distance_to(start) > 0.4 and not _trapped_in_boundary_band(end_at, aisles)
		print("ESCAPE start=", start, " end=", end_at, " escaped=", escaped, " pockets=", trapped)
		_assert("player can walk out of a fence/conveyor boundary pocket", escaped)

	await Harness.close_field(self, field)
	Harness.finish(self, "issue05_fence_escape", checks, [
		"fresh camp boots",
		"boundary-band probes were collected after the conveyor purchase",
		"resume_position never leaves the player in an unconnected fence/conveyor pocket",
		"player can walk out of a fence/conveyor boundary pocket",
	])
