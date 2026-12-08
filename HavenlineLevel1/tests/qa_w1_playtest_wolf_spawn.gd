extends SceneTree
const Session = preload("res://tests/lifecycle_test_profile.gd")

func _initialize() -> void:
	if not Session.isolated(self,"res://tests/qa_w1_playtest_wolf_spawn.gd"): run.call_deferred()

func run() -> void:
	var field = load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	await physics_frame
	field.set_physics_process(false)
	var screens_path := ProjectSettings.globalize_path("res://").path_join("../tools/havenline/four_screen_layout/screens.json")
	var specs: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(screens_path))
	var screens: Array[Vector2i] = []
	for name in ["fold7_cover","fold7_inner","flip7_inner","flip7_cover"]:
		var size: Array = specs[name].size
		screens.append(Vector2i(size[0],size[1]))
	var on_screen := 0
	var crowded := 0
	var nearby := 0
	var waves := 0
	var single_side := 0
	var raid_plans := 0
	field.field_env.set_perimeter(3,false)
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
		var sectors := {}
		for point: Vector3 in spots:
			var offset := point-player
			sectors[floori(fposmod(atan2(offset.z,offset.x)+PI/4,TAU)/(PI/2))] = true
		if spots.size() >= 3 and sectors.size() < 2: single_side += 1
		for gate in field.gates:
			var raid: PackedVector3Array = field.encounters.raids._spawn_points(gate)
			if raid.size() == field.encounters.raids.WAVE_LIMIT: raid_plans += 1
			for j in raid.size():
				if player.distance_to(raid[j]) < field.encounters.MIN_PLAYER_GAP: nearby += 1
				if field.camera.is_position_in_frustum(raid[j]+Vector3.UP): on_screen += 1
				for k in j:
					if raid[j].distance_to(raid[k]) < 6.0: crowded += 1
		for i in spots.size():
			if field.camera.is_position_in_frustum(spots[i]+Vector3.UP): on_screen += 1
			if player.distance_to(spots[i]) < field.encounters.MIN_PLAYER_GAP: nearby += 1
			for j in i:
				if spots[i].distance_to(spots[j]) < 6.0: crowded += 1
	print("200 plans: packs=",waves," on_screen=",on_screen," near=",nearby," crowded=",crowded," single_side=",single_side," raid_plans=",raid_plans)
	await Session.drain_field_audio(self,field)
	field.queue_free()
	await process_frame
	await process_frame
	quit(int(waves != 200 or raid_plans < 200 or on_screen+nearby+crowded+single_side != 0))
