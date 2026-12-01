extends "res://tests/qa_t11_basic_placement.gd"

func writer(profile: String) -> void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER]:
		open_site(id)
	field.actor.global_position = Vector3(-.60, 0, 1.8)
	verify("commit distinct first camp placement before fault", layout.relocate(COOKER, DEST + Vector2(-.25,0.)))
	field._persist_world()
	var start: Vector2 = layout.center(COOKER)
	var old_apron: Vector3 = field.lakeshore.apron_position()
	var old_input: Vector3 = field.lakeshore.cooker_input.global_position
	var original_revision: int = layout.route_revision
	var before := ledger()
	var primary: String = profile.path_join(field.FieldSave.PRIMARY)
	var original_hash := FileAccess.get_sha256(primary)
	verify("committed paid cooker fixture", not original_hash.is_empty() and not field.persist_blocked and field.lakeshore.available and start != DEST)
	key(KEY_L)
	verify("actual keyboard and map input produce legal preview", layout.active and preview_cooker())
	if checks.values().has(false): return
	var lock: String = profile.path_join(field.FieldSave.LOCK)
	var marker := lock.path_join("owner-" + str(OS.get_process_id()))
	if DirAccess.make_dir_absolute(lock) != OK:
		verify("create isolated held lock", false)
		return
	var f := FileAccess.open(marker, FileAccess.WRITE)
	if f == null:
		verify("create isolated owner marker", false)
		DirAccess.remove_absolute(lock)
		return
	f.close()
	field.set_physics_process(true)
	tap(layout.overlay.place.get_global_rect().get_center())
	verify("touch release consumes preview and moves live cooker before write", not layout.preview_set and layout.chosen.is_empty() and layout.center(COOKER).is_equal_approx(DEST) and not field.persist_blocked)
	field.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	verify("busy save leaves journal and purchase unchanged", field.persist_blocked and field.persist_error == "Field progress paused. Save error %d." % ERR_BUSY and FileAccess.get_sha256(primary) == original_hash and ledger() == before)
	verify("failed save leaves live cooker, input and routes placed", layout.center(COOKER).is_equal_approx(DEST) and (field.lakeshore.cooker_input.global_position-old_input).distance_to(layout.on_ground(DEST-start)) < .001 and layout.route_revision>original_revision)
	field.set_physics_process(false)
	DirAccess.remove_absolute(marker)
	DirAccess.remove_absolute(lock)
	report = {"xy":[start.x,start.y], "apron":[old_apron.x,old_apron.y,old_apron.z], "sha": original_hash}
	var out := FileAccess.open(profile.path_join("t11-placement-witness.json"),FileAccess.WRITE)
	out.store_string(JSON.stringify(report))
	out.close()

func placement_cold(profile: String) -> void:
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(profile.path_join("t11-placement-witness.json")))
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	var primary: String = profile.path_join(field.FieldSave.PRIMARY)
	if "--final" in OS.get_cmdline_user_args():
		verify("third process restores retried location with one purchase", not field.persist_blocked and layout.center(COOKER).is_equal_approx(DEST) and field.inventory.build_order.count(COOKER)==1 and FileAccess.get_sha256(primary)!=saved.sha)
		return
	verify("fresh process uses old cooker and operating apron", layout.center(COOKER).is_equal_approx(Vector2(saved.xy[0],saved.xy[1])) and field.lakeshore.apron_position().is_equal_approx(Vector3(saved.apron[0],saved.apron[1],saved.apron[2])) and not field.persist_blocked)
	verify("fresh process loads the exact original bytes and purchase", FileAccess.get_sha256(primary)==saved.sha and field.inventory.build_order.count(COOKER)==1)
	if "--retry" in OS.get_cmdline_user_args():
		var before := ledger()
		field.actor.global_position = Vector3(-.60, 0, 1.8)
		key(KEY_L)
		verify("unlocked retry previews legal target", layout.active and preview_cooker())
		tap(layout.overlay.place.get_global_rect().get_center())
		field.flush_saves()
		verify("unlocked retry commits move exactly once without a new debit", not field.persist_blocked and layout.center(COOKER).is_equal_approx(DEST) and ledger()==before and FileAccess.get_sha256(primary)!=saved.sha)
