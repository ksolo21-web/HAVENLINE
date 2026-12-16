extends SceneTree

const Session = preload("res://tests/lifecycle_test_profile.gd")
const DT := 1.0 / 60.0
const CREEP_RESOLUTION_M := 0.0005

func _initialize() -> void:
	if not Session.isolated(self, "res://tests/qa_w1_playtest_gait.gd"):
		run.call_deferred()

func local_joint(field, bone: int) -> Vector3:
	var rig: Skeleton3D = field.gait_motor.skeleton
	return field.actor.to_local(rig.to_global(rig.get_bone_global_pose(bone).origin))

func drive(field, direction: Vector2) -> void:
	var motor = field.gait_motor
	motor.step(field, direction, DT)
	field._step_character(DT, motor.last_travel_speed)
	await physics_frame

# Use the three torso bones' weighted vertices as the outside of Coat A.
# Compare the inner glove vertices in the same height/depth cross section.
func coat_probe(field) -> Dictionary:
	var rig: Skeleton3D = field.gait_motor.skeleton
	var part: MeshInstance3D
	for candidate: MeshInstance3D in field.hero_model.find_children("*", "MeshInstance3D"):
		if candidate.skin:
			part = candidate
			break
	var mesh := part.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = mesh[Mesh.ARRAY_VERTEX]
	var weights: PackedFloat32Array = mesh[Mesh.ARRAY_WEIGHTS]
	var indices: PackedInt32Array = mesh[Mesh.ARRAY_BONES]
	var width := weights.size() / vertices.size()
	var bind_bones := PackedInt32Array()
	for bind in part.skin.get_bind_count():
		bind_bones.append(rig.find_bone(part.skin.get_bind_name(bind)))
	var coat: Array = []
	var gloves: Array = []
	for index in vertices.size():
		var at := index * width
		if weights[at] < .75: continue
		var name := String(rig.get_bone_name(bind_bones[indices[at]]))
		if name in ["Spine", "Chest", "Pelvis"]:
			coat.append(index)
		elif name.begins_with("Hand"):
			gloves.append(index)
	return {"coat":coat,"gloves":gloves,"vertices":vertices,"weights":weights,"indices":indices,
		"width":width,"bindings":bind_bones,"skin":part.skin}

func skinned_point(index: int, model: Dictionary, transforms: Array[Transform3D]) -> Vector3:
	var point := Vector3.ZERO
	for influence in model.width:
		var at: int = index * model.width + influence
		var weight: float = model.weights[at]
		if weight > 0.0:
			point += (transforms[model.indices[at]] * model.vertices[index]) * weight
	return point

func coat_clearance(field, model: Dictionary) -> Vector2:
	var rig: Skeleton3D = field.gait_motor.skeleton
	var transforms: Array[Transform3D] = []
	var frame: Transform3D = field.actor.global_transform.affine_inverse() * rig.global_transform
	for bind in model.bindings.size():
		transforms.append(frame * rig.get_bone_global_pose(model.bindings[bind]) * model.skin.get_bind_pose(bind))
	var bins := {}
	const BUCKET := .05
	for index: int in model.coat:
		var p := skinned_point(index, model, transforms)
		var key := Vector3i(int(p.x >= 0.0), floori(p.y / BUCKET), floori(p.z / BUCKET))
		bins[key] = maxf(bins.get(key, 0.0), absf(p.x))
	var clearance := INF
	var overlapping_sections := 0.0
	for index: int in model.gloves:
		var p := skinned_point(index, model, transforms)
		var key := Vector3i(int(p.x >= 0.0), floori(p.y / BUCKET), floori(p.z / BUCKET))
		if bins.has(key):
			overlapping_sections += 1.0
			clearance = minf(clearance, absf(p.x) - bins[key])
		else:
			for coat_cell: Vector3i in bins:
				if coat_cell.x != key.x: continue
				var across := maxf(0.0, absf(p.x) - bins[coat_cell])
				var height := maxf(0.0, absf(p.y / BUCKET - coat_cell.y - .5) - .5) * BUCKET
				var depth := maxf(0.0, absf(p.z / BUCKET - coat_cell.z - .5) - .5) * BUCKET
				clearance = minf(clearance, Vector3(across, height, depth).length())
	return Vector2(clearance, overlapping_sections)

func sample_running_arms(field) -> Dictionary:
	var motor = field.gait_motor
	var least_wrist := INF
	var model := {}
	var least_clearance := INF
	var coat_samples := 0.0
	var angles: Array[float] = []
	var upper_angles: Array[float] = []
	var spread_squared := 0.0
	for tick in 120:
		await drive(field, Vector2.RIGHT)
		if tick < 60: continue
		if model.is_empty(): model = coat_probe(field)
		if tick % 3 == 0:
			var clearance := coat_clearance(field,model)
			least_clearance = minf(least_clearance,clearance.x)
			coat_samples += clearance.y
		for chain: Array in motor.glove_chains:
			var wrist := local_joint(field, chain[2])
			if absf(wrist.z) > 0.20: continue
			least_wrist = minf(least_wrist, absf(wrist.x))
			var arm := local_joint(field, chain[1]) - local_joint(field, chain[0])
			upper_angles.append(absf(rad_to_deg(asin(clampf(arm.normalized().x, -1.0, 1.0)))))
			var spread := (wrist - local_joint(field, chain[0])).normalized()
			var spread_degrees := absf(rad_to_deg(asin(clampf(spread.x, -1.0, 1.0))))
			angles.append(spread_degrees)
			spread_squared += spread_degrees * spread_degrees
	angles.sort()
	upper_angles.sort()
	return {"wrist_offset_m":least_wrist, "median_arm_spread_deg":angles[angles.size()/2],
		"rms_arm_spread_deg":sqrt(spread_squared / angles.size()),
		"coat_clearance_m":least_clearance, "coat_cross_section_overlaps":coat_samples,
		"maximum_arm_spread_deg":angles.back(),
		"median_upper_arm_abduction_deg":upper_angles[upper_angles.size()/2]}

func brake(field) -> Dictionary:
	var motor = field.gait_motor
	var stop_tick := -1
	var last_motion := -1
	var last_positions: Array[Transform3D] = [motor._boot_world(0), motor._boot_world(1)]
	var traveled := Vector2.ZERO
	var creep := 0.0
	var stop_tread := -1
	var stop_anchor := Vector3.ZERO
	var held_treads := PackedInt32Array([-1, -1])
	var held_anchors := PackedVector3Array([Vector3.ZERO, Vector3.ZERO])
	# The braked stance is held for BRAKE_SETTLE_S, then eased back into the
	# standing idle over BRAKE_RELEASE_S (gait_motor.gd). Hold-window metrics
	# (settle, travel, planted creep) only cover the hold; the release is
	# deliberate foot travel and is checked in qa_upright_travel.gd instead.
	var released := false
	for tick in 90:
		await drive(field, Vector2.ZERO)
		var boots: Array[Transform3D] = [motor._boot_world(0), motor._boot_world(1)]
		if "brake_hold_time" in motor and motor.brake_hold_time > motor.BRAKE_SETTLE_S: released = true
		if released:
			last_positions = boots
			continue
		if stop_tick >= 0:
			for side in 2:
				var delta := last_positions[side].origin.distance_to(boots[side].origin)
				if delta >= CREEP_RESOLUTION_M: last_motion = tick
				traveled[side] += delta
			if stop_tread >= 0 and motor.planted_tread == stop_tread:
				var tread: Vector3 = motor._contacts()[stop_tread]
				var drift := (tread - stop_anchor).slide(Vector3.UP).length()
				creep = maxf(creep, drift)
			if "brake_stance" in motor and not motor.brake_stance.is_empty():
				var points: PackedVector3Array = motor._contacts()
				if held_treads[0] < 0:
					for vertex in points.size():
						var side := int(Vector3(motor.samples[vertex][0]).x < 0.0)
						if held_treads[side] < 0 or points[vertex].y < held_anchors[side].y:
							held_treads[side] = vertex
							held_anchors[side] = points[vertex]
				for side in 2:
					var drift := points[held_treads[side]] - held_anchors[side]
					creep = maxf(creep, drift.slide(Vector3.UP).length())
		elif field.actor.velocity.length_squared() < 0.000001:
			stop_tick = tick
			last_motion = tick
			stop_tread = motor.planted_tread
			if stop_tread >= 0: stop_anchor = motor._contacts()[stop_tread]
		last_positions = boots
	return {"capsule_stop_tick":stop_tick, "settle_s":(last_motion-stop_tick)*DT,
		"support_travel_m":traveled[motor.support], "trailing_travel_m":traveled[1-motor.support],
		"planted_creep_mm":creep * 1000.0}

func reversal(field, running: bool) -> Dictionary:
	var initial: float = field.actor.rotation.y
	var prior := initial
	var first := 0.0
	var peak := 0.0
	var lean := 0.0
	for tick in 120:
		await drive(field, Vector2.RIGHT if running else Vector2.LEFT)
		var delta := absf(angle_difference(prior, field.actor.rotation.y))
		if first == 0.0 and delta > 0.00001: first = delta
		peak = maxf(peak, delta)
		lean = maxf(lean, absf(field.gait_motor.field_turn_lean))
		prior = field.actor.rotation.y
		if absf(angle_difference(initial, prior)) >= PI - .01:
			return {"seconds":(tick+1)*DT, "first_rad_s":first/DT, "peak_rad_s":peak/DT, "peak_lean_deg":rad_to_deg(lean)}
	return {}

func run() -> void:
	var field = load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	await physics_frame
	field.set_physics_process(false)
	field.actor.global_position = Vector3(30,0,24)
	var axis: Vector3 = field.camera.global_basis.x
	field.actor.rotation.y = atan2(axis.x,axis.z)
	var arms := await sample_running_arms(field)
	var stop := await brake(field)
	var pivot := await reversal(field, false)
	for tick in 90: await drive(field, Vector2.LEFT)
	var turn := await reversal(field, true)
	print("PLAYTEST_GAIT ", JSON.stringify({"arms":arms, "brake":stop, "pivot":pivot, "running_redirect":turn}))
	var ok: bool = absf(arms.wrist_offset_m - .258) <= .04 and absf(arms.maximum_arm_spread_deg - 18.0) <= 3.0
	ok = ok and is_finite(arms.coat_clearance_m) and arms.coat_clearance_m > 0.0
	ok = ok and stop.capsule_stop_tick >= 0 and stop.settle_s <= .30 and maxf(stop.support_travel_m, stop.trailing_travel_m) <= .25
	ok = ok and stop.planted_creep_mm < .05
	ok = ok and not pivot.is_empty() and not turn.is_empty()
	ok = ok and turn.get("peak_rad_s", INF) <= 5.51 and turn.get("first_rad_s", INF) < turn.get("peak_rad_s", 0.0) * .75
	await Session.drain_field_audio(self,field)
	field.queue_free()
	await process_frame
	await process_frame
	quit(int(not ok))
