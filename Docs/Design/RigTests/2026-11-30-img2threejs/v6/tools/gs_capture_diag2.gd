extends SceneTree
## Loom v5b evidence: Coat A hero (25k) + crowd LOD (8.5k) inside the real field_opening.tscn (its camera, lights,
## environment), default VRAM-compressed textures. Disposable profile only. Output: env LOOM_OUT.
var out := ""
func fb(sk: Skeleton3D, n: String) -> int:
	var i := sk.find_bone("mixamorig_" + n)
	if i < 0: i = sk.find_bone("mixamorig:" + n)
	return i
func axis_vec(a: String) -> Vector3:
	return Vector3(1,0,0) if a == "x" else (Vector3(0,1,0) if a == "y" else Vector3(0,0,1))
func apply_pose(sk: Skeleton3D, pose: Dictionary) -> void:
	sk.reset_bone_poses()
	for b in pose.keys():
		var bi := fb(sk, b)
		if bi < 0: continue
		var q: Quaternion = sk.get_bone_rest(bi).basis.get_rotation_quaternion()
		for r in pose[b]: q = q * Quaternion(axis_vec(r[0]), deg_to_rad(float(r[1])))
		sk.set_bone_pose_rotation(bi, q)
func grab(name: String) -> void:
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png"))
func inst(path: String, at: Vector3, yaw: float, parent: Node) -> Node3D:
	var n: Node3D = (load(path) as PackedScene).instantiate(); parent.add_child(n)
	n.global_position = at; n.rotation.y = yaw
	return n
func freeze_anim(n: Node, t: float) -> void:
	var ap: AnimationPlayer = n.find_children("*", "AnimationPlayer", true, false)[0]
	ap.play(ap.get_animation_list()[0]); ap.seek(t, true); ap.pause()
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	out = OS.get_environment("LOOM_OUT"); var tag := OS.get_environment("LOOM_TAG")
	var cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://gs_cfg.json"))
	var game = preload("res://field_opening.tscn").instantiate()
	root.add_child(game)
	for i in 30: await process_frame
	game.set_physics_process(false); game.set_process(false); game.opening_hud.hide()
	var cam: Camera3D = game.camera
	# move the player to clear snow (encounter wolves spawn on the opening spot); camera keeps the game offset
	var off0: Vector3 = cam.global_position - game.actor.global_position
	game.actor.global_position += Vector3(-3.2, 0, -2.4)
	cam.global_position = game.actor.global_position + off0
	if game.carry.rack: game.carry.rack.visible = false
	var a: Vector3 = game.actor.global_position
	for g in game.hero_model.find_children("*", "GeometryInstance3D", true, false): (g as GeometryInstance3D).visible = false
	var off: Vector3 = cam.global_position - a
	var yaw := atan2(off.x, off.z)
	var right := cam.global_basis.x.normalized(); right.y = 0; right = right.normalized()
	var info := {"actor": [a.x, a.y, a.z], "camera_pos": [cam.global_position.x, cam.global_position.y, cam.global_position.z],
		"camera_offset": [off.x, off.y, off.z], "projection": cam.projection, "size": cam.size, "fov": cam.fov,
		"viewport": [root.get_viewport().get_visible_rect().size.x, root.get_viewport().get_visible_rect().size.y],
		"renderer": RenderingServer.get_video_adapter_name() + " / " + RenderingServer.get_current_rendering_driver_name()}
	print("GS_JSON " + JSON.stringify(info))
	var hero := inst("res://h5b_walk.glb", a, yaw, game)
	var crowd := inst("res://c5b_walk.glb", a + right * 1.3, yaw, game)
	freeze_anim(hero, 0.3); freeze_anim(crowd, 0.3)
	await grab(tag + "_scene_hero_left_crowd_right_walk")
	# swap sides so each sits at the frame centre once
	hero.global_position = a - right * 1.3; crowd.global_position = a
	await grab(tag + "_scene_crowd_centre_hero_left_walk")
	hero.queue_free(); crowd.queue_free()
	# crate carry (Compass rule) on the rigged hero
	var h := inst("res://h5b.glb", a, yaw, game)
	var sk: Skeleton3D = h.find_children("*", "Skeleton3D", true, false)[0]
	apply_pose(sk, cfg["pose"])
	var pd: Dictionary = cfg["crate"]
	var ba := BoneAttachment3D.new(); sk.add_child(ba); ba.bone_name = sk.get_bone_name(fb(sk, pd["bone"]))
	var pinst: Node3D = (load(pd["file"]) as PackedScene).instantiate(); ba.add_child(pinst)
	var tm := StandardMaterial3D.new(); tm.albedo_color = Color.WHITE; tm.vertex_color_use_as_albedo = true; tm.vertex_color_is_srgb = true; tm.metallic = 0.18; tm.roughness = 0.42
	for ch in pinst.find_children("*", "MeshInstance3D", true, false): (ch as GeometryInstance3D).material_override = tm
	var r: Array = pd["rel"]
	pinst.transform = Transform3D(Basis(Vector3(r[0][0], r[1][0], r[2][0]), Vector3(r[0][1], r[1][1], r[2][1]), Vector3(r[0][2], r[1][2], r[2][2])), Vector3(r[0][3], r[1][3], r[2][3]))
	await grab(tag + "_scene_crate_gamecam")
	# front view in the same scene lighting (perspective 30deg, from the hero's facing side, chin height)
	var fc := Camera3D.new(); game.add_child(fc); fc.fov = 30; fc.current = true
	var fwd := Vector3(sin(yaw), 0, cos(yaw))
	fc.look_at_from_position(a + Vector3(0, 1.45, 0) + fwd * 2.6, a + Vector3(0, 1.40, 0), Vector3.UP)
	await grab(tag + "_scene_crate_front")
	fc.look_at_from_position(a + Vector3(0, 1.5, 0) + fwd * 1.1, a + Vector3(0, 1.48, 0), Vector3.UP)
	await grab(tag + "_scene_crate_front_close")
	if OS.get_environment("LOOM_DIAG") == "1":
		for g in h.find_children("*", "GeometryInstance3D", true, false): (g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		await grab(tag + "_diag_front_close_hero_no_self_shadow")
		for ch in pinst.find_children("*", "GeometryInstance3D", true, false): (ch as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		await grab(tag + "_diag_front_close_no_crate_shadow")
		for mi in h.find_children("*", "MeshInstance3D", true, false):
			var mm: StandardMaterial3D = (mi as MeshInstance3D).mesh.surface_get_material(0).duplicate()
			mm.normal_enabled = false; (mi as MeshInstance3D).material_override = mm
		await grab(tag + "_diag_front_close_no_normalmap")
		for mi in h.find_children("*", "MeshInstance3D", true, false):
			var mu: StandardMaterial3D = (mi as MeshInstance3D).mesh.surface_get_material(0).duplicate()
			mu.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; (mi as MeshInstance3D).material_override = mu
		await grab(tag + "_diag_front_close_unshaded")
		for mi in h.find_children("*", "MeshInstance3D", true, false): (mi as MeshInstance3D).material_override = null
		for L in game.find_children("*", "Light3D", true, false): print("LIGHT ", L.name, " ", L.get_class(), " shadow=", (L as Light3D).shadow_enabled, " energy=", (L as Light3D).light_energy)
		for L in game.find_children("*", "Light3D", true, false): (L as Light3D).shadow_enabled = false
		await grab(tag + "_diag2_no_light_shadows")
		for we in game.find_children("*", "WorldEnvironment", true, false):
			var en: Environment = (we as WorldEnvironment).environment
			print("ENV ssao=", en.ssao_enabled, " ssil=", en.ssil_enabled, " sdfgi=", en.sdfgi_enabled, " glow=", en.glow_enabled, " fog=", en.fog_enabled, " tonemap=", en.tonemap_mode)
			en.ssao_enabled = false; en.ssil_enabled = false
		await grab(tag + "_diag2_no_ssao")
		for L in game.find_children("*", "Light3D", true, false): (L as Light3D).visible = false
		await grab(tag + "_diag2_no_lights")
		h.queue_free(); h = inst(OS.get_environment("LOOM_ALT"), a, yaw, game)
		sk = h.find_children("*", "Skeleton3D", true, false)[0]; apply_pose(sk, cfg["pose"])
		await grab(tag + "_diag_front_close_alt")
	fc.current = false; cam.current = true
	h.queue_free()
	quit(0)
