extends SceneTree
## Smoke test for the Character1CoatA190.glb swap (Loom, 2026-12-02).
## Loads the LIVE field_opening.tscn (with the three preload paths + layout.json actor_height repointed),
## drives the real touch input through idle -> walk -> run -> idle, and captures one game-camera frame per state.
## Run non-headless for frames:  xvfb-run -a godot --rendering-driver opengl3 --path . --script res://tests/smoke_c1_tall_swap.gd -- <outdir>
const Profile = preload("res://opening_save.gd")
const Session = preload("res://tests/lifecycle_test_profile.gd")
var world
var out_dir := "/tmp"
var report := {}

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("/"): out_dir = a
	if "--lifecycle-fixture" in args:
		var guard := Profile.new()
		if not guard.configure(args):
			quit(2); return
		call_deferred("run")
		return
	var directory := Session.make_directory()
	var exe := OS.get_executable_path()
	var pass_args := PackedStringArray()
	for a in OS.get_cmdline_args():
		if a == "--" : break
		pass_args.append(a)
	pass_args.append_array(["--", Profile.FLAG + directory, "--lifecycle-fixture", out_dir])
	var o: Array = []
	var code := OS.execute(exe, pass_args, o, true)
	for m in o: print(String(m).strip_edges())
	Session.remove_owned(directory)
	quit(code)

func drive(point: Vector2, strength: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = 5
	event.position = point + strength * 82.
	world._input(event)

func snap(label: String) -> void:
	await process_frame
	await process_frame
	var img: Image = root.get_texture().get_image()
	if img and not img.is_empty():
		img.save_png(out_dir.path_join("smoke_%s.png" % label))
	var loco = world.character_kit.locomotion
	report[label] = {"gait": loco.current, "speed_mps": world.actor.velocity.length(), "frame": img != null and not img.is_empty()}

func run() -> void:
	Engine.physics_ticks_per_second = 120
	world = load("res://field_opening.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	await physics_frame
	for foe in world.enemies.duplicate(): world.encounters._remove(foe)
	world.encounters.remaining = 120.
	var rig: Skeleton3D = world.hero_model.find_children("*", "Skeleton3D", true, false)[0] if world.get("hero_model") else null
	var meshes: Array = world.actor.find_children("*", "MeshInstance3D", true, false)
	var box := AABB(); var first := true
	for m: MeshInstance3D in meshes:
		if m.skin == null: continue
		var b: AABB = m.global_transform * m.get_aabb()
		box = b if first else box.merge(b); first = false
	report.hero_bind_box_height_m = box.size.y
	report.hero_feet_y = box.position.y - world.actor.global_position.y
	if rig:
		var hand := rig.get_bone_global_pose(rig.find_bone("Hand.R"))
		report.hand_bone_world_scale = (rig.global_basis * hand.basis).get_scale().y
		report.bones = rig.get_bone_count()
	for tick in 60: await physics_frame
	await snap("idle")
	var origin: Vector2 = root.get_visible_rect().size * Vector2(.16, .72)
	var press := InputEventScreenTouch.new()
	press.index = 5; press.position = origin; press.pressed = true
	world._input(press)
	drive(origin, Vector2.RIGHT * .35)
	for tick in 150: await physics_frame
	await snap("walk")
	drive(origin, Vector2.RIGHT)
	for tick in 150: await physics_frame
	await snap("run")
	drive(origin, Vector2.ZERO)
	world.clear_touch()
	for tick in 150: await physics_frame
	await snap("idle_after")
	print("SMOKE_REPORT ", JSON.stringify(report))
	await Session.drain_field_audio(self, world)
	world.queue_free()
	await process_frame
	quit(0)
