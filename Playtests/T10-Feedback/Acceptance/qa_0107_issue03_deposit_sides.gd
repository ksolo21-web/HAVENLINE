extends SceneTree
## Audit issue 3: deposit / payment only works on one exact spot;
## vehicle plot can fall back on top of the garage.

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

func _descriptor_is_deposit(text: String) -> bool:
	var lower := text.to_lower()
	return lower.contains("deposit") or lower.contains("pad:") or lower.contains("stock") or lower.contains("unload")

func _storehouse_required() -> Array:
	var out: Array = []
	for row in Harness.sides_and_corners(Vector3.ZERO, 1.0, 1.0, 0.0):
		out.append("storehouse deposit accepted from " + String(row.name) + " (resting)")
		out.append("storehouse deposit accepted from " + String(row.name) + " (light_stick)")
	return out

func _probe_storehouse(approach: Dictionary) -> void:
	Harness.aim(field, approach.at, approach.angle)
	field.actor.velocity = Vector3.ZERO
	# Resting, no stick — then a light stick, because MOVEMENT_CANCEL_THRESHOLD is 0.0.
	for pass_name in ["resting", "light_stick"]:
		if pass_name == "light_stick" and "runner_requested_motion" in field:
			field.runner_requested_motion = true
		elif "runner_requested_motion" in field:
			field.runner_requested_motion = false
		if field.context and field.context.has_method("tick"):
			field.context.tick(field, 0.13)
		var target := ""
		if field.depot and field.depot.has_method("target_at"):
			target = String(field.depot.target_at(field.actor.global_position))
		var selected := ""
		if field.context and field.context.has_method("selected"):
			selected = String(field.context.selected())
		var described := ""
		if field.context and "descriptor" in field.context:
			# descriptor is a Dictionary (identity, kind, id). Do not call String(dict).
			described = Harness.describe(field.context.descriptor)
		var accepted := target != "" or _descriptor_is_deposit(selected) or _descriptor_is_deposit(described)
		print("DEPOSIT_SIDE ", approach.name, " ", pass_name, " target=", target, " selected=", selected, " descriptor=", described, " at=", field.actor.global_position)
		_assert("storehouse deposit accepted from " + String(approach.name) + " (" + pass_name + ")", accepted)
		if "runner_requested_motion" in field:
			field.runner_requested_motion = false

func _probe_plot(id: String, approach: Dictionary) -> void:
	Harness.aim(field, approach.at, approach.angle)
	field.actor.velocity = Vector3.ZERO
	if "runner_requested_motion" in field:
		field.runner_requested_motion = false
	if field.context and field.context.has_method("tick"):
		field.context.tick(field, 0.13)
	var selected := ""
	if field.context and field.context.has_method("selected"):
		selected = String(field.context.selected())
	var described := ""
	if field.context and "descriptor" in field.context:
		described = Harness.describe(field.context.descriptor)
	var reach_ok := false
	var anchor: Node3D = null
	if "carry" in field and field.carry and "receivers" in field.carry:
		var receivers = field.carry.receivers
		if receivers is Dictionary and receivers.has(id) and receivers[id] is Node3D:
			anchor = receivers[id]
	if anchor == null:
		anchor = Harness.offer_floor(field, id)
	if anchor and "Reach" in field and field.Reach:
		var distance: float = field.Reach.payment_distance(anchor, field.actor.global_position, field.layout.actor_radius)
		reach_ok = distance <= field.Reach.NEAR
	var accepted := reach_ok or selected.contains(id) or described.contains(id) or _descriptor_is_deposit(selected) or _descriptor_is_deposit(described)
	print("PLOT_SIDE ", id, " ", approach.name, " selected=", selected, " descriptor=", described, " reach_ok=", reach_ok, " at=", field.actor.global_position)
	_assert(id + " payment / deposit accepted from " + String(approach.name), accepted)

func _vehicle_plot_clear_of_garage() -> void:
	# camp_layout.center("snow_truck") is not the API: original[] only has buildings,
	# so that lookup SCRIPT ERRORs and must never be treated as a passing origin plot.
	var mark: Node3D = Harness.offer_floor(field, "snow_truck")
	if mark == null:
		print("VEHICLE_PLOT missing offer floor snow_truck; camp_layout.center is not valid for this id")
		_assert("truck plot is not left overlapping the garage in a full camp", false)
		return
	var plot: Vector3 = mark.global_position
	if not plot.is_finite():
		print("VEHICLE_PLOT offer floor has a non-finite position")
		_assert("truck plot is not left overlapping the garage in a full camp", false)
		return
	var garage_at := Vector3.ZERO
	var overlap := false
	if field.snow_truck and field.snow_truck.garage:
		garage_at = field.snow_truck.garage.global_position
		if field.snow_truck.has_method("garage_footprint") and field.field_env:
			var foot: Rect2 = field.snow_truck.garage_footprint(field.field_env.COURTS[2].w)
			overlap = foot.grow(0.08).has_point(Vector2(plot.x, plot.z))
		else:
			var garage_half := Vector3(2.16, 0, 2.60)
			overlap = absf(plot.x - garage_at.x) < garage_half.x + 1.2 and absf(plot.z - garage_at.z) < garage_half.z + 1.2
	else:
		print("VEHICLE_PLOT no garage node to compare against")
		_assert("truck plot is not left overlapping the garage in a full camp", false)
		return
	print("VEHICLE_PLOT plot=", plot, " garage=", garage_at, " overlap=", overlap)
	_assert("truck plot is not left overlapping the garage in a full camp", not overlap)
	for row in Harness.sides_and_corners(plot, 0.9, 0.9, 0.4):
		_probe_plot("snow_truck", row)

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
	# Fully built camp before testing the truck plot, as the audit requires.
	for id in ["camp_cooker", "meal_conveyor", "saw_bench", "quarry_drill", "snow_garage"]:
		_assert("setup " + id, Harness.fund(field, id))
		await Harness.wait_physics(self, 3)

	Harness.give_carried(field, "wood", 8, "deposit-side")
	Harness.give_carried(field, "stone", 8, "deposit-side")
	var house: Node3D = field.depot.house
	var center: Vector3 = house.global_position if house else field.depot.apron.global_position
	# FOOTPRINT is Rect2(-1.63, -1.17, 3.26, 2.35) in house local XZ.
	var approaches := Harness.sides_and_corners(center, 1.63, 1.17, 0.35)
	for row in approaches:
		_probe_storehouse(row)
		await Harness.wait_physics(self, 2)

	# Cooker / machine plot from every side if still present as a pad; otherwise the storehouse already covers deposit.
	if field.camp_layout and field.camp_layout.has_method("center"):
		var cooker_at: Vector2 = field.camp_layout.center("camp_cooker")
		var cooker := Vector3(cooker_at.x, 0, cooker_at.y)
		for row in Harness.sides_and_corners(cooker, 0.9, 0.9, 0.4):
			_probe_plot("camp_cooker", row)
			await Harness.wait_physics(self, 1)

	# Vehicle plot must not overlap the garage and must be payable from all sides.
	if not field.inventory.complete("snow_truck"):
		_vehicle_plot_clear_of_garage()
	else:
		print("VEHICLE_PLOT snow_truck is already complete; offer floor is gone")
		_assert("truck plot is not left overlapping the garage in a full camp", false)

	await Harness.close_field(self, field)
	var required: Array = ["fresh camp boots", "truck plot is not left overlapping the garage in a full camp"]
	required.append_array(_storehouse_required())
	Harness.finish(self, "issue03_deposit_sides", checks, required)
