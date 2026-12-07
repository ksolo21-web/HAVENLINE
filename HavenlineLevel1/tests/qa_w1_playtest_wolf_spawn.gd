extends SceneTree
const Session = preload("res://tests/lifecycle_test_profile.gd")

func _initialize() -> void:
	if not Session.isolated(self,"res://tests/qa_w1_playtest_wolf_spawn.gd"): run.call_deferred()

func run() -> void:
	var field = load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	await physics_frame
	field.set_physics_process(false)
	var screens := [Vector2i(1080,2520),Vector2i(1968,2184),Vector2i(1080,2520),Vector2i(948,1048)]
	var on_screen := 0
	var crowded := 0
	var nearby := 0
	var waves := 0
	for seed_id in 200:
		root.size = screens[seed_id%4]
		field.set_zoom_ratio(1.0 if seed_id % 8 < 4 else 2.0)
		var player := Vector3(0,0,0) if seed_id%3 == 0 else Vector3(35,0,-22)
		field.actor.position = player
		field.camera.global_position = player + field.camera_follow_offset
		field.camera.force_update_transform()
		field.encounters.rng.seed = seed_id
		var spots: Array = field.encounters._plan(field.encounters.anchor_for(player),player,[],4)
		if spots.size() >= 2: waves += 1
		for i in spots.size():
			if field.camera.is_position_in_frustum(spots[i]+Vector3.UP): on_screen += 1
			if player.distance_to(spots[i]) < 18.0: nearby += 1
			for j in i:
				if spots[i].distance_to(spots[j]) < 6.0: crowded += 1
	print("200 plans: packs=",waves," on_screen=",on_screen," near=",nearby," crowded=",crowded)
	await Session.drain_field_audio(self,field)
	field.queue_free()
	await process_frame
	await process_frame
	quit(int(waves != 200 or on_screen+nearby+crowded != 0))
