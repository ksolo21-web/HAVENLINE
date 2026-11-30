extends SceneTree
var out := "/workspace/c1-rig-test/renders/"
var report := {}
func find_type(n: Node, t: String) -> Node:
	if n.is_class(t): return n
	for c in n.get_children():
		var r = find_type(c, t)
		if r: return r
	return null
func shot(cam: Camera3D, pos: Vector3, target: Vector3, fov: float, name: String) -> void:
	cam.fov = fov
	cam.look_at_from_position(pos, target, Vector3.UP)
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(out + name + ".png")
func fb(sk: Skeleton3D, n: String) -> int:
	var i := sk.find_bone(n)
	if i < 0: i = sk.find_bone(n.replace(":", "_"))
	if i < 0: i = sk.find_bone(n.replace("mixamorig:", ""))
	return i
func bone_pos(sk: Skeleton3D, n: String) -> Vector3:
	return sk.global_transform * sk.get_bone_global_pose(fb(sk, n)).origin
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.55,0.6,0.66)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(1,1,1); e.ambient_light_energy = 0.6
	env.environment = e; root.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-40, 30, 0); sun.light_energy = 1.2; root.add_child(sun)
	var cam := Camera3D.new(); root.add_child(cam); cam.current = true
	for f: String in ["walking", "running", "rigged"]:
		var ps: PackedScene = load("res://%s.glb" % f)
		var inst := ps.instantiate(); root.add_child(inst)
		var sk: Skeleton3D = find_type(inst, "Skeleton3D")
		var ap: AnimationPlayer = find_type(inst, "AnimationPlayer")
		var fingers := 0
		for i in sk.get_bone_count():
			var bn := sk.get_bone_name(i)
			for k in ["Thumb","Index","Middle","Ring","Pinky"]:
				if bn.contains(k): fingers += 1
		var info := {"first_bones": [sk.get_bone_name(0), sk.get_bone_name(11)], "loaded": ps != null, "bones": sk.get_bone_count(), "finger_bones": fingers, "animations": []}
		if ap:
			info["animations"] = Array(ap.get_animation_list())
		var tag: String = f
		if ap and ap.get_animation_list().size() > 0:
			var an: String = ap.get_animation_list()[0]
			info["length_s"] = ap.get_animation(an).length
			ap.play(an); ap.seek(ap.get_animation(an).length * 0.25, true); ap.pause()
		for i in 4: await process_frame
		var hips := bone_pos(sk, "mixamorig:Hips")
		var c := Vector3(hips.x, 0.95, hips.z)
		await shot(cam, c + Vector3(0, 0.1, 3.6), c, 40, tag + "_front")
		await shot(cam, c + Vector3(3.6, 0.1, 0), c, 40, tag + "_side")
		await shot(cam, c + Vector3(-2.6, 0.4, -2.6), c, 40, tag + "_back34")
		for side: String in ["Left", "Right"]:
			var h := bone_pos(sk, "mixamorig:%sHand" % side)
			var m := bone_pos(sk, "mixamorig:%sHandMiddle1" % side)
			var tip := (h + m) * 0.5
			var outward := Vector3(1 if side == "Left" else -1, 0, 0)
			await shot(cam, tip + Vector3(0, 0.05, 0.38), tip, 35, "%s_hand%s_front" % [tag, side])
			await shot(cam, tip + outward * 0.38 + Vector3(0, 0.08, 0.0), tip, 35, "%s_hand%s_outer" % [tag, side])
		if f == "rigged":
			# curl only the right index finger 60 deg per joint, to show whether neighbours are fused
			for side: String in ["Right", "Left"]:
				for k in [1, 2, 3]:
					var bi := fb(sk, "mixamorig:%sHandIndex%d" % [side, k])
					var axis := Vector3(1, 0, 0)
					sk.set_bone_pose_rotation(bi, sk.get_bone_rest(bi).basis.get_rotation_quaternion() * Quaternion(axis, deg_to_rad(60)))
				for i in 3: await process_frame
				var h2 := bone_pos(sk, "mixamorig:%sHand" % side)
				var m2 := bone_pos(sk, "mixamorig:%sHandMiddle1" % side)
				var tip2 := (h2 + m2) * 0.5
				await shot(cam, tip2 + Vector3(0, 0.05, 0.38), tip2, 35, "rigged_index_curl_%s_front" % side)
				await shot(cam, tip2 + Vector3(0, 0.38, 0.05), tip2, 35, "rigged_index_curl_%s_top" % side)
		report[f] = info
		inst.queue_free()
		await process_frame
	var fh := FileAccess.open(out + "godot_report.json", FileAccess.WRITE)
	fh.store_string(JSON.stringify(report, "  ")); fh.close()
	print(JSON.stringify(report))
	quit()
