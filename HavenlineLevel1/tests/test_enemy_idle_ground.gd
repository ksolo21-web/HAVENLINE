extends SceneTree
## Samples the Idle clip of each final enemy GLB and skins the lowest vertices
## on the CPU. Before: the delivered clip. After: enemy_idle_ground.gd applied.
## Pass: lowest idle vertex within 0.5 cm of the ground, never below -0.5 cm.

const Ground := preload("res://enemy_idle_ground.gd")
const SAMPLES := 120
const TOLERANCE := 0.005
var failures: Array[String] = []


func _initialize() -> void:
	run.call_deferred()


func lowest(model: Node3D) -> float:
	var player := Ground.find_first(model, "AnimationPlayer") as AnimationPlayer
	var skeleton := Ground.find_first(model, "Skeleton3D") as Skeleton3D
	var meshes: Array[MeshInstance3D] = []
	for node in model.find_children("*", "MeshInstance3D", true, false):
		if (node as MeshInstance3D).skin: meshes.append(node)
	var clip := player.get_animation("Idle")
	var low := INF
	var candidates := {}
	for sample in SAMPLES:
		player.play("Idle")
		player.seek(clip.length * sample / float(SAMPLES), true)
		skeleton.force_update_all_bone_transforms()
		var poses: Array[Transform3D] = []
		for bone in skeleton.get_bone_count():
			poses.append(skeleton.global_transform * skeleton.get_bone_global_pose(bone))
		for mesh in meshes:
			var skin := mesh.skin
			var binds: Array[Transform3D] = []
			for bind in skin.get_bind_count():
				var bone := skin.get_bind_bone(bind)
				if bone < 0: bone = skeleton.find_bone(skin.get_bind_name(bind))
				binds.append(poses[bone] * skin.get_bind_pose(bind))
			for surface in mesh.mesh.get_surface_count():
				var arrays := mesh.mesh.surface_get_arrays(surface)
				var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
				var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
				var per := bones.size() / verts.size()
				var key := "%s/%d" % [mesh.get_path(), surface]
				var pick: PackedInt32Array = candidates.get(key, PackedInt32Array())
				var first := not candidates.has(key)
				var ys := PackedFloat32Array()
				if first:
					for v in verts.size(): pick.append(v)
				for v in pick:
					var at := Vector3.ZERO
					for k in per:
						var w: float = weights[v * per + k]
						if w > 0.0: at += (binds[bones[v * per + k]] * verts[v]) * w
					var y := model.to_local(at).y
					low = minf(low, y)
					if first: ys.append(y)
				if first:
					var floor_y := INF
					for y in ys: floor_y = minf(floor_y, y)
					var low_band := PackedInt32Array()
					for v in ys.size():
						if ys[v] < floor_y + 0.25: low_band.append(v)
					candidates[key] = low_band
	return low


func measure(kind: String, corrected: bool) -> float:
	var model: Node3D = load(Ground.MODELS[kind]).instantiate()
	root.add_child(model)
	if corrected: Ground.correct_idle(model, kind)
	var low := lowest(model)
	model.free()
	return low


func run() -> void:
	var report := {}
	for kind: String in Ground.MODELS:
		var before := measure(kind, false)
		var after := measure(kind, true)
		report[kind] = {"before_cm": snappedf(-before * 100.0, 0.001), "before_m": before, "after_lowest_cm": snappedf(after * 100.0, 0.01),
			"lift_cm": snappedf(Ground.IDLE_LIFT[kind] * 100.0, 0.01)}
		if after < -TOLERANCE: failures.append("%s idle sinks %.2f cm" % [kind, -after * 100.0])
		if after > TOLERANCE: failures.append("%s idle floats %.2f cm" % [kind, after * 100.0])
	print("ENEMY_IDLE_GROUND ", JSON.stringify({"models": report, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
