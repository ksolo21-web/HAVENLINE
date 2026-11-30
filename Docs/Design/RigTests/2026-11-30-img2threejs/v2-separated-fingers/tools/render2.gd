extends SceneTree
var out := "/workspace/c1-rig-test/renders_v2/"
var report := {}
func find_type(n: Node, t: String) -> Node:
	if n.is_class(t): return n
	for c in n.get_children():
		var r = find_type(c, t)
		if r: return r
	return null
func fb(sk: Skeleton3D, n: String) -> int:
	var i := sk.find_bone(n)
	if i < 0: i = sk.find_bone(n.replace(":", "_"))
	return i
func bone_pos(sk: Skeleton3D, n: String) -> Vector3:
	return sk.global_transform * sk.get_bone_global_pose(fb(sk, n)).origin
func shot(cam: Camera3D, pos: Vector3, target: Vector3, up: Vector3, fov: float, name: String) -> void:
	cam.fov = fov
	cam.look_at_from_position(pos, target, up)
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(out + name + ".png")
func set_curl(sk: Skeleton3D, side: String, fingers: Array, deg: float) -> void:
	for f in ["Index", "Middle", "Ring", "Pinky"]:
		for k in [1, 2, 3]:
			var bi := fb(sk, "mixamorig:%sHand%s%d" % [side, f, k])
			var a := deg_to_rad(deg) if fingers.has(f) else 0.0
			sk.set_bone_pose_rotation(bi, sk.get_bone_rest(bi).basis.get_rotation_quaternion() * Quaternion(Vector3(1, 0, 0), a))
func hand_shots(cam: Camera3D, sk: Skeleton3D, tag: String) -> void:
	for side: String in ["Left", "Right"]:
		var h := bone_pos(sk, "mixamorig:%sHand" % side)
		var m := bone_pos(sk, "mixamorig:%sHandMiddle1" % side)
		var c := (h + m) * 0.5 + (m - h) * 0.4
		var outward := Vector3(1 if side == "Left" else -1, 0, 0)
		await shot(cam, c + Vector3(0, 0.03, 0.34), c, Vector3.UP, 35, "%s_%s_front" % [tag, side])
		await shot(cam, c + Vector3(0, 0.34, 0.01), c, Vector3(0, 0, -1), 35, "%s_%s_top" % [tag, side])
		await shot(cam, c + Vector3(0, -0.34, 0.01), c, Vector3(0, 0, 1), 35, "%s_%s_under" % [tag, side])
		await shot(cam, c + outward * 0.34 + Vector3(0, 0.05, 0.05), c, Vector3.UP, 35, "%s_%s_outer" % [tag, side])
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.55,0.6,0.66)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(1,1,1); e.ambient_light_energy = 0.6
	env.environment = e; root.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-40, 30, 0); sun.light_energy = 1.2; root.add_child(sun)
	var cam := Camera3D.new(); root.add_child(cam); cam.current = true
	for f: String in ["v2walking", "v2running", "v2rigged", "v1rigged"]:
		var ps: PackedScene = load("res://%s.glb" % f)
		var inst := ps.instantiate(); root.add_child(inst)
		var sk: Skeleton3D = find_type(inst, "Skeleton3D")
		var ap: AnimationPlayer = find_type(inst, "AnimationPlayer")
		var fingers := 0
		for i in sk.get_bone_count():
			for k in ["Thumb","Index","Middle","Ring","Pinky"]:
				if sk.get_bone_name(i).contains(k): fingers += 1
		var info := {"loaded": ps != null, "bones": sk.get_bone_count(), "finger_bones": fingers, "animations": []}
		if ap:
			info["animations"] = Array(ap.get_animation_list())
			if ap.get_animation_list().size() > 0:
				var an: String = ap.get_animation_list()[0]
				info["length_s"] = ap.get_animation(an).length
				ap.play(an); ap.seek(ap.get_animation(an).length * 0.25, true); ap.pause()
		for i in 4: await process_frame
		var hips := bone_pos(sk, "mixamorig:Hips")
		var c := Vector3(hips.x, 0.95, hips.z)
		if f != "v1rigged":
			await shot(cam, c + Vector3(0, 0.1, 3.6), c, Vector3.UP, 40, f + "_body_front")
			await shot(cam, c + Vector3(3.6, 0.1, 0), c, Vector3.UP, 40, f + "_body_side")
		if f == "v2walking" or f == "v2running":
			await hand_shots(cam, sk, f + "_hand")
		if f == "v2rigged" or f == "v1rigged":
			await hand_shots(cam, sk, f + "_rest")
			set_curl(sk, "Left", ["Index"], 70); set_curl(sk, "Right", ["Index"], 70)
			await hand_shots(cam, sk, f + "_indexcurl")
			set_curl(sk, "Left", ["Index", "Ring"], 70); set_curl(sk, "Right", ["Index", "Ring"], 70)
			await hand_shots(cam, sk, f + "_alternate")
			set_curl(sk, "Left", ["Index", "Middle", "Ring", "Pinky"], 75); set_curl(sk, "Right", ["Index", "Middle", "Ring", "Pinky"], 75)
			await hand_shots(cam, sk, f + "_fist")
		report[f] = info
		inst.queue_free()
		await process_frame
	var fh := FileAccess.open(out + "godot_report.json", FileAccess.WRITE)
	fh.store_string(JSON.stringify(report, "  ")); fh.close()
	print(JSON.stringify(report))
	quit()
