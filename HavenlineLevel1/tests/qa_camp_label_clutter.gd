extends SceneTree

const Session := preload("res://tests/lifecycle_test_profile.gd")

func _initialize() -> void:
	Session.prepare_headless_fields(self)
	run.call_deferred()

func run() -> void:
	var world = load("res://field_opening.tscn").instantiate()
	root.add_child(world)
	Session._prime_headless_models(world.get_instance_id())
	world.set_physics_process(false)
	var dock = world.opening_hud.camp_dock
	var compass = world.opening_hud.get_node("HomeCompass")
	dock.tracking = "home"
	dock.tracking_name = "  "
	world.actor.global_position = dock.tracked_point() + Vector3(0, 0, 2)
	compass._refresh_destination()
	var empty_hidden: bool = not compass.visible
	dock.tracking_name = "Camp plot"
	compass._refresh_destination()
	var named_visible: bool = compass.visible and compass.label.text == "Camp plot  2 m"
	var on_bay := true
	for kind: String in world.depot.labels:
		var label: Label3D = world.depot.labels[kind]
		on_bay = (on_bay and label.billboard == BaseMaterial3D.BILLBOARD_DISABLED
			and label.global_position.is_equal_approx(world.depot.house.bay_label_position(kind))
			and label.global_basis.z.normalized().is_equal_approx(Vector3.UP))
	print("CAMP_LABEL_CLUTTER ", JSON.stringify({"empty_hidden": empty_hidden, "named_visible": named_visible, "stock_on_bay": on_bay}))
	await Session.drain_field_audio(self, world)
	world.queue_free()
	await process_frame
	quit(int(not (empty_hidden and named_visible and on_bay)))
