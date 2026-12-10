extends SceneTree
## Controlled renderer comparison. Both modes pose the same live actors at
## the same numbered physics frames under an ordinary live pine.
const Profile := preload("res://opening_save.gd")
const Quality := preload("res://orbit_visual_quality.gd")
const FRAMES := 40
const WARM := 16

class PairedSightline extends "res://field_resource_sightline.gd":
	var combat_enabled := true

	func _combatants(world: Node3D) -> Array[Node3D]:
		if combat_enabled: return super(world)
		var none: Array[Node3D] = []
		return none

var field
var fight: Array[Node3D] = []
var worker: Node3D
var center: Vector3
var frame := 0
var physics_start := 0
var physics_elapsed := 0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var guard := Profile.new()
	if not guard.configure(OS.get_cmdline_user_args()) or DisplayServer.get_name() == "headless":
		quit(2)
		return
	seed(113010)
	root.disable_3d = true
	field = load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	field.graphics.set_preset(Quality.Preset.HIGH)
	for i in 12: await RenderingServer.frame_post_draw
	root.disable_3d = false
	for existing in field.enemies.duplicate(): field.encounters._remove(existing)
	var sight := PairedSightline.new()
	field.field_env.resource_sightline = sight
	var pine: Node3D = field.resource_tree
	center = pine.global_position
	worker = field.survivor.actor
	worker.show()
	for i in 2:
		var at := center + Vector3(0.6 + i * 0.35, 0.0, 0.9)
		var enemy: Node3D = field.encounters._add(at, i == 1, 9010 + i, at, false, "alpha_wolf" if i == 1 else "wolf")
		fight.append(enemy)
		enemy.retarget(field.actor if i == 0 else worker, "player" if i == 0 else "survivor")
	field.camera.global_position = center + field.camera_follow_offset
	physics_frame.connect(pose_encounter)
	process_frame.connect(sample_physics)
	var samples := {}
	var order := [true, false] if "--on-first" in OS.get_cmdline_user_args() else [false, true]
	for enabled: bool in order:
		sight.combat_enabled = enabled
		frame = 0
		# Fade over the same fixed ticks in both modes. Rasterize only the
		# final warm frames to compile the shaders before taking samples.
		RenderingServer.render_loop_enabled = false
		for i in WARM - 2: await process_frame
		RenderingServer.render_loop_enabled = true
		for i in 2: await RenderingServer.frame_post_draw
		var costs: Array[float] = []
		var physics: Array[float] = []
		var previous := Time.get_ticks_usec()
		for i in FRAMES:
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			costs.append((now - previous) / 1000.0)
			physics.append(physics_elapsed / 1000.0)
			previous = now
		if (sight.combat_slots[0].w > 0.99 and sight.combat_slots[1].w > 0.99) != enabled:
			push_error("The paired fight did not exercise both combat apertures")
			quit(1)
			return
		samples["on" if enabled else "off"] = {"frame_ms": summary(costs), "physics_ms": summary(physics)}
	print("CANOPY_PAIR ",JSON.stringify({"level":field.inventory.settlement.level,"width":root.size.x,
		"height":root.size.y,"frames":FRAMES,"renderer":RenderingServer.get_video_adapter_name(),"samples":samples}))
	physics_frame.disconnect(pose_encounter)
	process_frame.disconnect(sample_physics)
	await preload("res://tests/lifecycle_test_profile.gd").drain_field_audio(self, field)
	field.free()
	quit()

func pose_encounter() -> void:
	physics_start = Time.get_ticks_usec()
	var swing := sin(float(frame) * 0.23)
	field.actor.global_position = center + Vector3(0.85, 0.0, 1.75 + swing * 0.12)
	worker.global_position = center + Vector3(-0.78, 0.0, 1.68)
	fight[0].global_position = center + Vector3(0.88 - swing * 0.15, 0.0, 0.50)
	fight[1].global_position = center + Vector3(-0.78, 0.0, 0.12 + swing * 0.16)
	for enemy in fight:
		enemy.rotation.y = 0.2
		enemy._attack_pose("Bite", fposmod(float(frame) / 40.0, 1.0))
	field.forest.advance(1.0 / 60.0, true)
	frame += 1

func sample_physics() -> void:
	if physics_start > 0: physics_elapsed = Time.get_ticks_usec() - physics_start

func summary(values: Array[float]) -> Dictionary:
	var total := 0.0
	for value in values: total += value
	values.sort()
	return {"mean": total / values.size(), "p95": values[ceili(values.size() * .95) - 1],
		"p99": values[ceili(values.size() * .99) - 1], "max": values.back()}
