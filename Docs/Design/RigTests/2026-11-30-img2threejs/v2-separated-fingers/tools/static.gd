extends SceneTree
var out := "/workspace/c1-rig-test/renders_repair/"
func shot(cam: Camera3D, pos: Vector3, target: Vector3, up: Vector3, fov: float, name: String) -> void:
	cam.fov = fov
	cam.look_at_from_position(pos, target, up)
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(out + name + ".png")
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.55,0.6,0.66)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(1,1,1); e.ambient_light_energy = 0.6
	env.environment = e; root.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-40, 30, 0); sun.light_energy = 1.2; root.add_child(sun)
	var cam := Camera3D.new(); root.add_child(cam); cam.current = true
	var T = JSON.parse_string(FileAccess.get_file_as_string("res://hand_targets.json"))
	for f: String in ["original", "repaired"]:
		var inst: Node3D = (load("res://%s.glb" % f) as PackedScene).instantiate(); root.add_child(inst)
		for i in 3: await process_frame
		for s: String in ["Left", "Right"]:
			var c := Vector3(T[s]["center"][0], T[s]["center"][1], T[s]["center"][2])
			var d := Vector3(T[s]["dir"][0], T[s]["dir"][1], T[s]["dir"][2])
			var tip := c + d * 0.03
			await shot(cam, tip + Vector3(0, 0, 0.32), tip, Vector3.UP, 35, "%s_hand%s_front" % [f, s])
			await shot(cam, tip + Vector3(0, 0.32, 0.01), tip, Vector3(0,0,-1), 35, "%s_hand%s_top" % [f, s])
			await shot(cam, tip + Vector3(0, -0.32, 0.01), tip, Vector3(0,0,1), 35, "%s_hand%s_under" % [f, s])
			await shot(cam, tip + d * 0.32 + Vector3(0, 0.02, 0), tip, Vector3.UP, 35, "%s_hand%s_endon" % [f, s])
		inst.queue_free(); await process_frame
	quit()
