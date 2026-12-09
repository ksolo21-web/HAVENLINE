extends SceneTree
## Kaleb's counter attendant ruling (2026-12-08): the brown-haired customer,
## cust_brown_f. Installs field_counter_attendant.gd on a bare counter with the
## live customer factory (field_human.gd configure), then checks the model path,
## the Palm.R hand attachment and, by CPU skinning the posed mesh, that her
## lowest vertex sits on the counter floor within 1 cm at every idle phase.
## Note: the attendant script is not wired into the live self-service counter
## and is excluded from the Android export (verify_level1_apk LEGACY_PATHS).

const Attendant := preload("res://field_counter_attendant.gd")
const Counter := preload("res://field_counter.gd")
const Human := preload("res://field_human.gd")
const MODEL := "res://assets/settlement_people/cust_brown_f.glb"
const TOLERANCE := 0.01
const PHASES := 12
var failures: Array[String] = []


func _initialize() -> void:
	run.call_deferred()


func check(condition: bool, label: String) -> void:
	if not condition: failures.append(label)


func make_customer(id: String) -> Node3D:
	var person := Human.new()
	person.configure(id)
	return person


func lowest(body: Node3D, frame: Node3D) -> float:
	var skeleton := body.skeleton as Skeleton3D
	skeleton.force_update_all_bone_transforms()
	var poses: Array[Transform3D] = []
	for bone in skeleton.get_bone_count():
		poses.append(skeleton.global_transform * skeleton.get_bone_global_pose(bone))
	var low := INF
	for node in body.body_model.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if not mesh.skin: continue
		var binds: Array[Transform3D] = []
		for bind in mesh.skin.get_bind_count():
			var bone := mesh.skin.get_bind_bone(bind)
			if bone < 0: bone = skeleton.find_bone(mesh.skin.get_bind_name(bind))
			binds.append(poses[bone] * mesh.skin.get_bind_pose(bind))
		for surface in mesh.mesh.get_surface_count():
			var arrays := mesh.mesh.surface_get_arrays(surface)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var per := bones.size() / verts.size()
			for v in verts.size():
				var at := Vector3.ZERO
				for k in per:
					var w: float = weights[v * per + k]
					if w > 0.0: at += (binds[bones[v * per + k]] * verts[v]) * w
				low = minf(low, frame.to_local(at).y)
	return low


func run() -> void:
	var counter: Node3D = Counter.new()
	root.add_child(counter)
	var attendant = Attendant.new()
	attendant.install(counter, make_customer)
	var body: Node3D = attendant.body
	check(body != null and body.get_parent() == counter, "attendant body installed on the counter")
	check(body.identity == "cust_brown_f", "attendant uses cust_brown_f, got " + str(body.identity))
	check(body.body_model != null and body.body_model.scene_file_path == MODEL, "attendant model path is " + MODEL)
	check(attendant.palm != null and attendant.palm.bone_name == "Palm.R", "hand attachment is bound to Palm.R")
	check(body.skeleton != null and body.skeleton.find_bone("Palm.R") >= 0, "cust_brown_f skeleton has Palm.R")
	check(body.position.is_equal_approx(Attendant.BOARD_STANCE), "attendant stands at BOARD_STANCE behind the counter")
	check(body.global_transform.basis.get_scale().is_equal_approx(Vector3.ONE), "attendant keeps unit scale")
	var feet := []
	for i in PHASES:
		attendant.phase = float(i) / PHASES
		body.pose("idle", attendant.phase)
		var low := lowest(body, counter)
		feet.append(snappedf(low * 100.0, 0.01))
		check(absf(low) <= TOLERANCE, "idle phase %d feet %.2f cm off the counter floor" % [i, low * 100.0])
	var hand: Vector3 = counter.to_local(attendant.hand())
	check(hand.y > 0.6 and hand.y < 1.6, "Palm.R hand height %.2f m is plausible" % hand.y)
	print("COUNTER_ATTENDANT ", JSON.stringify({"model": body.body_model.scene_file_path if body.body_model else "",
		"bone": attendant.palm.bone_name if attendant.palm else "", "hand_y_m": snappedf(hand.y, 0.001),
		"idle_feet_cm": feet, "failures": failures}))
	# The bare counter never ran setup(), so its member guard body is not parented.
	if is_instance_valid(counter.guard) and counter.guard.get_parent() == null: counter.guard.free()
	counter.queue_free()
	for i in 3: await process_frame
	quit(0 if failures.is_empty() else 1)
