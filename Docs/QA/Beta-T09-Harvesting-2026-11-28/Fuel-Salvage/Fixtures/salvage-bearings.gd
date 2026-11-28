extends SceneTree
var field: Node3D

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	field = load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	current_scene = field
	for i in 9: await physics_frame
	for wolf in field.enemies.duplicate(): field.encounters._remove(wolf)
	field.encounters.remaining = 180.
	var choice := OS.get_environment("T09_HERO").to_int()
	if choice in [2,3,4]: assert(field.set_player_character(choice))
	var source = field.fuel_salvage
	var outcomes := {}
	for heading in [0,45,90,135,180,225,270,315]:
		source.restore({"stock":10,"return_left":0})
		field.context.reset()
		var normal := Vector3(sin(deg_to_rad(heading)),0.,cos(deg_to_rad(heading)))
		field.actor.global_position = source.SITE + normal * 1.42
		field.actor.rotation.y = atan2(-normal.x, -normal.z)
		field.actor.velocity = Vector3.ZERO
		var error := INF
		var tick := -1
		for n in 95:
			await physics_frame
			if source.supply < 10:
				error = source.last_contact_error
				tick = n
				break
		outcomes[str(heading)] = {"accepted":source.supply == 9, "contact_m":error if is_finite(error) else null,"tick":tick,"pos":str(field.actor.global_position)}
	source.restore({"stock":10,"return_left":0})
	field.context.reset()
	field.actor.global_position = source.SITE + Vector3.RIGHT*2.15
	field.actor.rotation.y = -PI * .5
	for i in 65: await physics_frame
	var miss: bool = source.supply == 10 and not source.tool.visible and field.character_kit.active
	print("COMPASS ", JSON.stringify({"outcomes":outcomes,"out_of_range_zero":miss}))
	var failed := not miss or outcomes.values().any(func(o):return not o.accepted)
	await preload("res://tests/lifecycle_test_profile.gd").drain_field_audio(self, field)
	field.queue_free()
	for i in 4: await process_frame
	quit(int(failed))
