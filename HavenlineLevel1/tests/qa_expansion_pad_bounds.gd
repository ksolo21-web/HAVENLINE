extends SceneTree

const Catalog := preload("res://field_camp_catalog.gd")
const Session := preload("res://tests/lifecycle_test_profile.gd")
const Layout := preload("res://field_camp_layout.gd")

func _initialize() -> void:
	Session.prepare_headless_fields(self)
	run.call_deferred()

func run() -> void:
	var world = load("res://field_opening.tscn").instantiate()
	root.add_child(world)
	Session._prime_headless_models(world.get_instance_id())
	world.set_physics_process(false)
	world.persist_requested = false
	var failures: Array[String] = []
	for id: String in ["expansion_1", "expansion_2"]:
		var pad: Node3D = world.offer_floors[id]
		var deck: MeshInstance3D = pad.get_node("Platform")
		var extents: AABB = deck.global_transform * deck.get_aabb()
		var plot := Rect2(extents.position.x, extents.position.z, extents.size.x, extents.size.z)
		for level in range(1, 11):
			var plan := Catalog.plan(level)
			var fence := Catalog.polygon(plan.fence)
			if not Catalog.fits_rect(fence, plot.grow(Layout.CLEARANCE)):
				failures.append("%s L%d pad and clearance cross the fence" % [id, level])
			var gate := Catalog.gate_position(plan, "gate-south")
			var approach := Rect2(gate - Vector2(1.06, 2.55), Vector2(2.12, 2.55))
			if approach.intersects(plot.grow(Layout.CLEARANCE)) or Catalog.lane_rect(plan).intersects(plot.grow(Layout.CLEARANCE)):
				failures.append("%s L%d obstructs a gate or queue approach" % [id, level])
		if pad.has_meta(&"outside_camp_payment") and pad.get_meta(&"outside_camp_payment"):
			failures.append(id + " has an exterior tender point")
		var axes_pad: Node3D = world.offer_floors[world.Progress.AXES]
		if world.Reach.payment_distance(axes_pad, pad.global_position, world.layout.actor_radius) <= world.Reach.NEAR:
			failures.append(id + " can immediately tender the next axe upgrade from the same standing point")
	print("EXPANSION_PAD_BOUNDS ", JSON.stringify(failures))
	await Session.drain_field_audio(self, world)
	world.queue_free()
	await process_frame
	quit(int(not failures.is_empty()))
