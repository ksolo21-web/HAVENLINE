extends SceneTree
const Session = preload("res://tests/lifecycle_test_profile.gd")
const Profile = preload("res://opening_save.gd")
const Workshop = preload("res://tests/qa_workshop_profile.gd")
const Registry = preload("res://levels/level_registry.gd")

func _initialize() -> void:
	if not Session.isolated(self,"res://tests/qa_buy_plot_survivor_height.gd"):
		run.call_deferred()

func rendered_height(model: Node3D) -> float:
	var top := -INF
	var bottom := INF
	for mesh: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if not mesh.is_visible_in_tree(): continue
		var skeleton := mesh.get_node_or_null(mesh.skeleton) as Skeleton3D
		var skin := mesh.skin
		if skeleton == null or skin == null: return -1.0
		var palette: Array[Transform3D] = []
		for bind in skin.get_bind_count():
			var bone := skin.get_bind_bone(bind)
			if bone < 0: bone = skeleton.find_bone(skin.get_bind_name(bind))
			if bone < 0: return -1.0
			palette.append(skeleton.get_bone_global_pose(bone) * skin.get_bind_pose(bind))
		# The headless renderer has no GPU skinning. Apply the same bind
		# palette and weights to the equipped rig's actual body vertices.
		for surface in mesh.mesh.get_surface_count():
			var arrays := mesh.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			@warning_ignore("integer_division")
			var influences := bones.size() / vertices.size()
			for i in vertices.size():
				var point := Vector3.ZERO
				for j in influences:
					var slot := i * influences + j
					if weights[slot] > 0.0:
						point += (palette[bones[slot]] * vertices[i]) * weights[slot]
				var y := (mesh.global_transform * point).y
				top = maxf(top,y)
				bottom = minf(bottom,y)
	return top - bottom

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not Profile.new().configure(args) or not Workshop.install_earned_start(args,6):
		quit(2)
		return
	var field = load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	await physics_frame
	field.set_physics_process(false)
	var key := Registry.SECOND_SURVIVOR_KEY
	var bought := Workshop.fund_legacy(field.inventory,[key])
	field._finish_purchase(key)
	field.settlement_loop.sync_second_survivor()
	var crew = field.settlement_loop.second_survivor
	var height := {"rescued": -1.0, "recruited": -1.0}
	if bought and field.inventory.complete(key) and is_instance_valid(crew):
		for actor in [field.survivor.actor,crew.actor]: actor.pose("idle",0.0)
		await process_frame
		height.rescued = rendered_height(field.survivor.actor.body_model)
		height.recruited = rendered_height(crew.actor.body_model)
	var locks: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://levels/data/locks.json"))
	var ok := height.values().all(func(metres): return absf(metres - locks.survivor_height_m) <= .01)
	print("BUY_PLOT_SURVIVOR_HEIGHT ",JSON.stringify(height))
	if not ok: push_error("The rendered buy-plot survivors must measure 1.90 m")
	await Session.drain_field_audio(self,field)
	quit(int(not ok))
