extends SceneTree
## The level-complete vessel is Loom's strongbox (cargo crate split into body + lid), its lid opens on
## the confirmed reveal, and the plain crate is only the fallback / dog stand-in model.
const Scene = preload("res://field_opening.tscn")
const Session = preload("res://tests/lifecycle_test_profile.gd")
const Effects = preload("res://field_level_complete_effects.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)

func run() -> void:
	Session.prepare_headless_fields(self)
	var world = Scene.instantiate()
	root.add_child(world)
	Session._prime_headless_models(world.get_instance_id())
	world.set_physics_process(false)
	world.carry.set_physics_process(false)
	world.persist_requested = false
	check(ResourceLoader.exists(Effects.STRONGBOX), "strongbox.glb resolves at its project path")
	for reduced in [false, true]:
		var effects = world.settlement_loop.completion.effects
		effects.install(world)
		effects.clear()
		await process_frame
		effects.open([{"id": "gems", "kind": "gems", "qty": 3, "label": "Gems"}], reduced)
		var started := Time.get_ticks_msec()
		while not is_instance_valid(effects.vessel) and Time.get_ticks_msec() - started < 60000:
			await process_frame
		var tag := "reduced motion" if reduced else "normal motion"
		check(is_instance_valid(effects.vessel), "%s: a vessel is placed after the grant opens" % tag)
		if not is_instance_valid(effects.vessel):
			continue
		check(effects.vessel.name == "ConfirmedCompletionStrongbox", "%s: the vessel is the strongbox, not the grey crate" % tag)
		var hinge := effects.vessel.find_child("LidHinge", true, false) as Node3D
		var body: Node = effects.vessel.find_child("StrongboxBody", true, false)
		check(hinge != null and body != null, "%s: strongbox has a body and a lid hinge" % tag)
		var painted := false
		for mesh: MeshInstance3D in effects.vessel.find_children("*", "MeshInstance3D", true, false):
			var paint := mesh.get_active_material(0) as BaseMaterial3D
			if paint != null and paint.resource_name == "Havenline Supply Paint":
				painted = paint.vertex_color_use_as_albedo
		check(painted, "%s: the supply paint uses its vertex colour" % tag)
		if hinge != null:
			if reduced:
				check(is_equal_approx(hinge.rotation_degrees.x, -Effects.STRONGBOX_LID_OPEN), "reduced motion: the lid is open at once")
			else:
				check(absf(hinge.rotation_degrees.x) < Effects.STRONGBOX_LID_OPEN, "normal motion: the lid is still opening on the first frame")
				await create_timer(Effects.STRONGBOX_LID_TIME + 0.3).timeout
				check(is_equal_approx(hinge.rotation_degrees.x, -Effects.STRONGBOX_LID_OPEN), "normal motion: the lid finishes open")
		effects.clear()
	print("STRONGBOX checks: %d, failures: %d" % [checks, failures])
	quit(1 if failures else 0)
