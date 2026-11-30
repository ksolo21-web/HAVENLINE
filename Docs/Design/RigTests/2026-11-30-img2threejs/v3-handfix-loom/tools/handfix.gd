extends SceneTree
# Loom hand-fix renders. Config: res://cfg.json  {out, models:[{tag,file}], poses:{name:{bone:[[axis,deg]]}}, handle:{Left:{c,axis,r,len}},
#   jobs: ["closeups","gamecam","motion"], motion:{frames, seq:[[poseA,poseB],...]}}
var cfg := {}
var out := ""
func find_type(n: Node, t: String) -> Node:
	if n.is_class(t): return n
	for c in n.get_children():
		var r = find_type(c, t)
		if r: return r
	return null
func fb(sk: Skeleton3D, n: String) -> int:
	var i := sk.find_bone("mixamorig_" + n)
	if i < 0: i = sk.find_bone("mixamorig:" + n)
	return i
func bone_world(sk: Skeleton3D, n: String) -> Vector3:
	return sk.global_transform * sk.get_bone_global_pose(fb(sk, n)).origin
func axis_vec(a: String) -> Vector3:
	return Vector3(1,0,0) if a == "x" else (Vector3(0,1,0) if a == "y" else Vector3(0,0,1))
func apply_pose(sk: Skeleton3D, pose: Dictionary, wgt: float = 1.0) -> void:
	sk.reset_bone_poses()
	for b in pose.keys():
		var bi := fb(sk, b)
		if bi < 0: continue
		var q: Quaternion = sk.get_bone_rest(bi).basis.get_rotation_quaternion()
		for r in pose[b]:
			q = q * Quaternion(axis_vec(r[0]), deg_to_rad(float(r[1]) * wgt))
		sk.set_bone_pose_rotation(bi, q)
func blend_pose(sk: Skeleton3D, a: Dictionary, b: Dictionary, t: float) -> void:
	sk.reset_bone_poses()
	var keys := {}
	for k in a.keys(): keys[k] = true
	for k in b.keys(): keys[k] = true
	for bn in keys.keys():
		var bi := fb(sk, bn)
		if bi < 0: continue
		var rest: Quaternion = sk.get_bone_rest(bi).basis.get_rotation_quaternion()
		var qa := rest
		var qb := rest
		if a.has(bn):
			for r in a[bn]: qa = qa * Quaternion(axis_vec(r[0]), deg_to_rad(float(r[1])))
		if b.has(bn):
			for r in b[bn]: qb = qb * Quaternion(axis_vec(r[0]), deg_to_rad(float(r[1])))
		sk.set_bone_pose_rotation(bi, qa.slerp(qb, t))
func shot(cam: Camera3D, pos: Vector3, target: Vector3, up: Vector3, name: String) -> void:
	cam.look_at_from_position(pos, target, up)
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(out + name + ".png")
func hand_center(sk: Skeleton3D, side: String) -> Vector3:
	var h := bone_world(sk, side + "Hand")
	var m := bone_world(sk, side + "HandMiddle1")
	return (h + m) * 0.5 + (m - h) * 0.45 + Vector3(0, -0.01, -0.01)
func views(side: String) -> Dictionary:
	var o := 1.0 if side == "Left" else -1.0
	return {"top": [Vector3(0.0, 0.36, 0.012), Vector3(0, 0, -1)], "under": [Vector3(0.0, -0.36, 0.012), Vector3(0, 0, 1)],
		"front": [Vector3(0.0, 0.03, 0.36), Vector3.UP], "back": [Vector3(0.0, 0.03, -0.36), Vector3.UP],
		"tip": [Vector3(0.36 * o, 0.04, 0.0), Vector3.UP], "three4": [Vector3(0.2 * o, 0.24, 0.2), Vector3.UP],
		"three4u": [Vector3(0.2 * o, -0.22, 0.22), Vector3.UP]}
var handles := []
func make_handles(sk: Skeleton3D) -> void:
	for h in handles:
		if is_instance_valid(h): h.queue_free()
	handles.clear()
	if not cfg.has("handle"): return
	for side in ["Left", "Right"]:
		var hd: Dictionary = cfg["handle"][side]
		var ba := BoneAttachment3D.new(); sk.add_child(ba); ba.bone_name = sk.get_bone_name(fb(sk, side + "Hand"))
		var mi := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = hd["r"]; cm.bottom_radius = hd["r"]; cm.height = hd["len"]
		var mat := StandardMaterial3D.new(); mat.albedo_color = Color(0.55, 0.38, 0.22); mat.roughness = 0.8; cm.material = mat
		mi.mesh = cm; ba.add_child(mi)
		var c: Array = hd["c"]; var ax: Array = hd["axis"]
		var wt := Transform3D(Basis(Quaternion(Vector3.UP, Vector3(ax[0], ax[1], ax[2]).normalized())), Vector3(c[0], c[1], c[2]))
		# rest: bone attachment follows the bone global pose; set local so that at rest the cylinder sits at wt
		var hb := sk.global_transform * sk.get_bone_global_rest(fb(sk, side + "Hand"))
		mi.transform = hb.affine_inverse() * wt
		mi.visible = false
		handles.append(mi)
func show_handles(v: bool) -> void:
	for h in handles:
		if is_instance_valid(h): h.visible = v
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var f := FileAccess.open("res://cfg.json", FileAccess.READ)
	cfg = JSON.parse_string(f.get_as_text()); out = cfg["out"]
	DirAccess.make_dir_recursive_absolute(out)
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(cfg.get("bg", [0.55,0.6,0.66])[0], cfg.get("bg", [0.55,0.6,0.66])[1], cfg.get("bg", [0.55,0.6,0.66])[2])
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(1,1,1); e.ambient_light_energy = 0.6
	env.environment = e; root.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-40, 30, 0); sun.light_energy = 1.2; root.add_child(sun)
	var fill := DirectionalLight3D.new(); fill.rotation_degrees = Vector3(30, -150, 0); fill.light_energy = 0.35; root.add_child(fill)
	var cam := Camera3D.new(); root.add_child(cam); cam.current = true
	var poses: Dictionary = cfg["poses"]
	for md in cfg["models"]:
		var ps: PackedScene = load(md["file"])
		var inst: Node3D = ps.instantiate(); root.add_child(inst)
		var sk: Skeleton3D = find_type(inst, "Skeleton3D")
		var ap: AnimationPlayer = find_type(inst, "AnimationPlayer")
		for i in 3: await process_frame
		make_handles(sk)
		var tag: String = md["tag"]
		if md.get("debug_wall", false):
			var mi: MeshInstance3D = find_type(inst, "MeshInstance3D")
			var dm := StandardMaterial3D.new(); dm.albedo_color = Color(1, 0, 0); dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; dm.cull_mode = BaseMaterial3D.CULL_DISABLED
			if mi.mesh.get_surface_count() > 1: mi.set_surface_override_material(1, dm)
			var dm0 := StandardMaterial3D.new(); dm0.albedo_color = Color(0.2, 0.9, 0.2); dm0.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			if md.get("debug_unshaded", false):
				var mu: BaseMaterial3D = mi.mesh.surface_get_material(0).duplicate(); mu.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mi.set_surface_override_material(0, mu)
			if md.get("debug_nonormalmap", false):
				var mn: BaseMaterial3D = mi.mesh.surface_get_material(0).duplicate(); mn.normal_enabled = false; mi.set_surface_override_material(0, mn)
			if md.get("debug_backface", false):
				var mat0: Material = mi.mesh.surface_get_material(0).duplicate(); mat0.cull_mode = BaseMaterial3D.CULL_BACK; mi.set_surface_override_material(0, mat0)
		if cfg["jobs"].has("closeups"):
			cam.projection = Camera3D.PROJECTION_PERSPECTIVE; cam.fov = 30
			for pn in cfg.get("closeup_poses", poses.keys()):
				apply_pose(sk, poses[pn]); show_handles(pn.begins_with("grip"))
				for i in 2: await process_frame
				for side in ["Left", "Right"]:
					var c := hand_center(sk, side); var vv := views(side)
					for vn in cfg.get("views", vv.keys()):
						await shot(cam, c + vv[vn][0], c, vv[vn][1], "%s_%s_%s_%s" % [tag, pn, side, vn])
			show_handles(false); sk.reset_bone_poses()
		if cfg["jobs"].has("gamecam"):
			var actor := inst.global_position
			for gp in cfg.get("gamecam_poses", ["rest"]):
				if gp == "walk" and ap:
					var an: String = ap.get_animation_list()[0]
					ap.play(an); ap.seek(ap.get_animation(an).length * 0.25, true); ap.pause()
				else:
					if ap: ap.stop()
					apply_pose(sk, poses[gp]); show_handles(gp.begins_with("grip"))
				for i in 3: await process_frame
				for sz in [13.0, 6.5]:
					cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = sz
					await shot(cam, actor + Vector3(7, 11, 11), actor, Vector3.UP, "%s_gamecam_%s_size%s" % [tag, gp, str(sz).replace(".", "p")])
				show_handles(false)
			cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		if cfg["jobs"].has("motion"):
			cam.projection = Camera3D.PROJECTION_PERSPECTIVE; cam.fov = 30
			for clip in cfg["motion"]:
				var nf: int = clip["frames"]; var seq: Array = clip["seq"]
				show_handles(clip.get("handle", false))
				var k := 0
				for seg in seq:
					for fi in nf:
						var t := float(fi) / float(nf)
						t = t * t * (3.0 - 2.0 * t)
						blend_pose(sk, poses[seg[0]], poses[seg[1]], t)
						for i in 2: await process_frame
						var side: String = clip["side"]; var c := hand_center(sk, side); var vv := views(side)
						await shot(cam, c + vv[clip["view"]][0], c, vv[clip["view"]][1], "%s_motion_%s_%04d" % [tag, clip["name"], k])
						k += 1
				show_handles(false)
		if cfg["jobs"].has("walkcycle") and ap:
			var an: String = ap.get_animation_list()[0]; var L := ap.get_animation(an).length
			ap.play(an); ap.pause()
			var nfw: int = cfg.get("walk_frames", 24)
			for fi in nfw:
				ap.seek(L * float(fi) / float(nfw), true)
				for i in 2: await process_frame
				var actor := inst.global_position
				cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 6.5
				await shot(cam, actor + Vector3(7, 11, 11), actor, Vector3.UP, "%s_walk_gamecam6p5_%04d" % [tag, fi])
				cam.projection = Camera3D.PROJECTION_PERSPECTIVE; cam.fov = 30
				var c := hand_center(sk, "Right")
				await shot(cam, c + Vector3(-0.25, 0.1, 0.3), c, Vector3.UP, "%s_walk_handR_%04d" % [tag, fi])
		inst.queue_free()
		for i in 3: await process_frame
	print("RENDER_DONE")
	quit()
