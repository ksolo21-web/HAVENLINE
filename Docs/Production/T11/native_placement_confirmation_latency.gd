extends "res://tests/qa_t11_basic_placement.gd"

func writer(profile: String) -> void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER]:
		open_site(id)
	var requested := 0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--history="): requested = int(arg.trim_prefix("--history="))
	var accepted := 0
	for i in requested:
		if field.inventory.collect("placement-bench-gather-%07d" % i, "wood"): accepted += 1
	if accepted > 0: verify("synthetic history banks stock", field.inventory.deposit("wood", accepted))
	field.actor.global_position = Vector3(-.60, 0, 1.8)
	field._persist_world()
	var primary: String = profile.path_join(field.FieldSave.PRIMARY)
	verify("paid camp and requested history committed", not field.persist_blocked and field.lakeshore.available and accepted == requested)
	var before := ledger()
	var intervals: Array[float] = []
	key(KEY_L)
	for sample in 8:
		verify("select-%d" % sample, select_cooker_by_keys())
		var goal := DEST + (Vector2(-.25, 0.) if sample % 2 else Vector2.ZERO)
		tap(layout.map_camera.unproject_position(layout.on_ground(goal)))
		verify("legal-%d" % sample, layout.preview_set and layout.candidate_reason.is_empty())
		var sha_before := FileAccess.get_sha256(primary)
		field.set_physics_process(true)
		var began := Time.get_ticks_usec()
		tap(layout.overlay.place.get_global_rect().get_center())
		intervals.append((Time.get_ticks_usec() - began) / 1000.0)
		field.set_physics_process(false)
		verify("durable-%d" % sample, not field.persist_blocked and layout.center(COOKER).is_equal_approx(goal) and not layout.preview_set and FileAccess.get_sha256(primary) != sha_before and ledger() == before)
		if checks.values().has(false): break
	report = {"requested_history":requested, "receipt_count":field.inventory.collected.size(),"move_wall_ms":intervals,"save_bytes":FileAccess.get_file_as_bytes(primary).size(),"compressed":FileAccess.get_file_as_bytes(primary).slice(0,4).get_string_from_ascii() == "GCPF"}
