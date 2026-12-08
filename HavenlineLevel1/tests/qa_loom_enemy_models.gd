extends SceneTree

const Pressure := preload("res://field_camp_pressure.gd")
const Scene := preload("res://field_opening.tscn")
const Session := preload("res://tests/lifecycle_test_profile.gd")
const WOLF := ["Idle", "Walk", "Hurt", "Fall", "Brace", "Bite", "Recover"]
const ATTACKER := ["Idle", "Walk", "Run", "Attack", "Hit", "Death"]
const PILFERER := ["Idle", "Walk", "Run", "Grab", "Hit", "Death"]
const TYPES := {"wolf": WOLF, "alpha_wolf": WOLF, "raider": ATTACKER, "polar_bear": ATTACKER, "pilferer": PILFERER}
var failures: Array[String] = []
var rigs := {}
var ground := {}

func _initialize() -> void:
	Session.prepare_headless_fields(self)
	run.call_deferred()

func check(condition: bool, label: String) -> void:
	if not condition: failures.append(label)

func rest_ground(enemy: Node3D, mesh: MeshInstance3D, rig: Skeleton3D) -> float:
	var skin := mesh.skin
	var rest_palette: Array[Transform3D] = []
	for bind in skin.get_bind_count():
		var bone := skin.get_bind_bone(bind)
		if bone < 0: bone = rig.find_bone(skin.get_bind_name(bind))
		rest_palette.append(rig.get_bone_global_rest(bone) * skin.get_bind_pose(bind))
	var in_actor := enemy.global_transform.affine_inverse() * mesh.global_transform
	var lowest := INF
	# The imported mesh box precedes skinning and can include a rig-axis correction.
	for surface in mesh.mesh.get_surface_count():
		var arrays := mesh.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var joints: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		@warning_ignore("integer_division")
		var stride := joints.size() / vertices.size()
		for vertex in vertices.size():
			var posed := Vector3.ZERO
			for influence in stride:
				var slot := vertex * stride + influence
				if weights[slot] > 0.0:
					posed += (rest_palette[joints[slot]] * vertices[vertex]) * weights[slot]
			lowest = minf(lowest, (in_actor * posed).y)
	return lowest

func run() -> void:
	var field = Scene.instantiate()
	root.add_child(field)
	field.set_physics_process(false)
	field.persist_requested = false
	for id: String in TYPES:
		var data: Dictionary = Pressure.data.enemy_types[id]
		var expected := "res://assets/field/%s.glb" % ("hostile_wolf" if id == "wolf" else id)
		check(data.model_path == expected and ResourceLoader.exists(expected), id + " model path")
		check(data.stand_in.tint == "#ffffff" and data.stand_in.status == "AUTHORED", id + " authored paint")
		var at := Vector3(float(rigs.size()) * 3.0, 0.0, 19.0)
		field.encounters.serial += 1
		var enemy = field.encounters._add(at, id == "alpha_wolf", field.encounters.serial, at, true, id)
		check(enemy.visual.scene_file_path == expected or enemy.visual.find_children("*", "Node3D", true, false).any(
			func(node: Node): return node.scene_file_path == expected), id + " uses its model in the field")
		for clip: String in TYPES[id]:
			check(enemy.animator.has_animation(clip), id + " missing " + clip)
			if enemy.animator.has_animation(clip):
				var loops: bool = enemy.animator.get_animation(clip).loop_mode == Animation.LOOP_LINEAR
				check(loops == (clip in ["Idle", "Walk", "Run"]), id + " loop policy " + clip)
		var rig := enemy.visual.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		ground[id] = rest_ground(enemy, enemy.surface, rig)
		check(absf(ground[id]) <= .02, id + " ground point")
		var bones := PackedStringArray()
		for slot in rig.get_bone_count(): bones.append(String(rig.get_bone_name(slot)))
		bones.sort()
		rigs[id] = Array(bones)
		if id == "raider":
			check(enemy.visual.find_child("Socket_Weapon_R", true, false) != null
				and enemy.visual.find_child("RaiderAxe", true, false) != null, "Raider socket holds the approved axe")
		if id == "pilferer": check(enemy.visual.find_child("Socket_Sack", true, false) != null, "Pilferer back socket")
	check(rigs.alpha_wolf.size() == 26 and rigs.alpha_wolf == rigs.wolf, "Wolf and alpha share the 26 bone names")
	check(not FileAccess.get_file_as_string("res://field_enemy.gd").contains("TEMPORARY_STAND_IN"), "Temporary marker removed")
	print("LOOM_ENEMY_MODELS ", JSON.stringify({"types": TYPES.keys(), "ground_y_m": ground, "failures": failures}))
	await Session.drain_field_audio(self, field)
	field.free()
	quit(int(not failures.is_empty()))
