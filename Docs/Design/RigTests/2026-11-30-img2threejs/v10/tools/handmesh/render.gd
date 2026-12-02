extends SceneTree
# Loom render: env R_POSES, R_SPEC (json list of shots), R_OUT. shot: {name,pose,tool:{file,bone,rel}|null,size,target:[x,y,z]|"bone:Name",dir:[x,y,z],w,h}
var f := 0
var shots: Array
var poses: Dictionary
var OUT := ""
var cam: Camera3D
var si := 0
var inst: Node3D
var tool: Node3D
var sk: Skeleton3D
func find_sk(n: Node) -> Skeleton3D:
	if n is Skeleton3D: return n
	for c in n.get_children():
		var r = find_sk(c)
		if r: return r
	return null
func bidx(name: String) -> int:
	for i in sk.get_bone_count():
		var b := sk.get_bone_name(i)
		if b == name or b.ends_with(":" + name) or b.ends_with("_" + name): return i
	return -1
func bone_world(name: String) -> Transform3D:
	return sk.global_transform * sk.get_bone_global_pose(bidx(name))
func setup(s: Dictionary):
	if inst: inst.free()
	if tool: tool.free(); tool = null
	inst = load("res://hero.glb").instantiate(); get_root().add_child(inst); sk = find_sk(inst)
	var ap = inst.find_child("AnimationPlayer", true, false)
	if ap: ap.stop()
	for i in sk.get_bone_count(): sk.set_bone_pose_rotation(i, sk.get_bone_rest(i).basis.get_rotation_quaternion()); sk.set_bone_pose_position(i, sk.get_bone_rest(i).origin)
	var pose: Dictionary = poses[s["pose"]]
	for bn in pose.keys():
		var i := bidx(bn)
		if i < 0: continue
		var q: Quaternion = sk.get_bone_rest(i).basis.get_rotation_quaternion()
		for r in pose[bn]:
			var ax := Vector3(1, 0, 0) if r[0] == "x" else (Vector3(0, 1, 0) if r[0] == "y" else Vector3(0, 0, 1))
			q = q * Quaternion(ax, deg_to_rad(float(r[1])))
		sk.set_bone_pose_rotation(i, q)
	sk.force_update_all_bone_transforms()
	if s.get("tool") != null:
		var e: Dictionary = s["tool"]; var hw := bone_world(e["bone"]); var m: Array = e["rel"]
		var rel := Transform3D(Basis(Vector3(m[0][0], m[1][0], m[2][0]), Vector3(m[0][1], m[1][1], m[2][1]), Vector3(m[0][2], m[1][2], m[2][2])), Vector3(m[0][3], m[1][3], m[2][3]))
		tool = load("res://" + String(e["file"]).get_file()).instantiate(); get_root().add_child(tool); tool.global_transform = hw * rel
func _init():
	poses = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("R_POSES")))
	shots = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("R_SPEC"))); OUT = OS.get_environment("R_OUT")
	var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.55, 0.6, 0.66)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.6, 0.6, 0.6); we.environment = e; get_root().add_child(we)
	var l := DirectionalLight3D.new(); get_root().add_child(l); l.look_at_from_position(Vector3(3, 6, 4), Vector3.ZERO)
	cam = Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; get_root().add_child(cam); cam.current = true
func _process(_d) -> bool:
	f += 1
	if si >= shots.size(): quit(); return false
	var s: Dictionary = shots[si]
	if f % 5 == 1:
		get_root().size = Vector2i(int(s.get("w", 1280)), int(s.get("h", 720)))
		setup(s)
	if f % 5 == 3:
		cam.size = float(s["size"]); var tg := Vector3.ZERO
		if typeof(s["target"]) == TYPE_STRING: tg = bone_world(String(s["target"]).substr(5)).origin
		else: tg = Vector3(s["target"][0], s["target"][1], s["target"][2])
		var d: Array = s["dir"]; cam.look_at_from_position(tg + Vector3(d[0], d[1], d[2]), tg)
	if f % 5 == 0:
		get_root().get_texture().get_image().save_png("%s/%s.png" % [OUT, s["name"]])
		si += 1
	return false
