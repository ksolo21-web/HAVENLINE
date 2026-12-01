extends "res://tests/qa_t11_basic_placement.gd"

func writer(profile: String) -> void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER]: open_site(id)
	var history := 60000
	for i in history:
		if not field.inventory.collect("async-probe-gather-%07d" % i, "wood"):
			verify("receipt history collects", false)
			return
	verify("large synthetic receipt history banks stock", field.inventory.deposit("wood", history))
	field.actor.global_position = Vector3(-.60, 0, 1.8)
	field._persist_world()
	var primary: String = profile.path_join(field.FieldSave.PRIMARY)
	var hash_before := FileAccess.get_sha256(primary)
	var start: Vector2 = layout.center(COOKER)
	var route_before: int = layout.route_revision
	var before := ledger()
	key(KEY_L)
	verify("real modal produces safe cooker preview", layout.active and preview_cooker())
	if checks.values().has(false): return
	var lock_dir: String = profile.path_join(field.FieldSave.LOCK)
	var owner := lock_dir.path_join("owner-%d" % OS.get_process_id())
	var should_fail := "--fault" in OS.get_cmdline_user_args()
	if should_fail:
		if DirAccess.make_dir_absolute(lock_dir) != OK:
			verify("test acquires error fixture", false)
			return
		var marker := FileAccess.open(owner, FileAccess.WRITE)
		if marker == null:
			verify("test writes error fixture", false)
			DirAccess.remove_absolute(lock_dir)
			return
		marker.close()

	# Drive the native writer directly with a prospective layout snapshot.
	# No shipping handler is installed, regular simulation is frozen for the proof.
	var capture := func() -> Dictionary:
		var latest: Dictionary = field._capture_save()
		var staged_layout: Dictionary = latest.state.world.layout
		staged_layout[COOKER] = [DEST.x, DEST.y]
		return latest

	var scheduler = field.save_scheduler
	scheduler.last_start_msec = -1000000
	var started := Time.get_ticks_usec()
	scheduler.request()
	var reply: Dictionary = scheduler.poll(capture)
	var capture_ms := (Time.get_ticks_usec() - started) / 1000.
	verify("request returns pending without publishing position", reply.is_empty() and scheduler.busy() and layout.center(COOKER).is_equal_approx(start) and layout.route_revision == route_before)
	var ticks := 0
	while ticks < 4000 and reply.is_empty():
		ticks += 1
		OS.delay_msec(1)
		await process_frame
		reply = scheduler.poll(capture)
	verify("native writer returns a decisive result", not reply.is_empty() and not scheduler.busy())
	var wait_ms := (Time.get_ticks_usec() - started) / 1000.
	verify("world and routes are unchanged before observing result", layout.center(COOKER).is_equal_approx(start) and layout.route_revision == route_before and ledger()==before)
	if should_fail:
		verify("busy journal rejected candidate and preserved bytes", reply.get("result",-1)==ERR_BUSY and FileAccess.get_sha256(primary)==hash_before)
		DirAccess.remove_absolute(owner)
		DirAccess.remove_absolute(lock_dir)
	else:
		var persisted: Dictionary = reply.get("state",{})
		verify("native result echoes exact saved destination", reply.get("result",-1)==OK and persisted.get("world",{}).get("layout",{}).get(COOKER,[])==[DEST.x,DEST.y] and FileAccess.get_sha256(primary)!=hash_before)
		if not checks.values().has(false):
			var proposed: Dictionary = persisted.world.layout
			verify("apply only after matched native success", layout.restore(proposed) and layout.center(COOKER).is_equal_approx(DEST) and layout.route_revision>route_before and ledger()==before)
	var want: Vector2 = start if should_fail else DEST
	report = {"xy":[want.x,want.y],"sha":FileAccess.get_sha256(primary),"capture_enqueue_ms":capture_ms,"result_ms":wait_ms,"fault":should_fail,"receipt_count":field.inventory.collected.size(),"polls":ticks,"wood":int(field.inventory.stored.wood)}
	var witness := FileAccess.open(profile.path_join("t11-placement-witness.json"),FileAccess.WRITE)
	witness.store_string(JSON.stringify(report))
	witness.close()

func placement_cold(profile: String) -> void:
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(profile.path_join("t11-placement-witness.json")))
	verify("cold process agrees with exact committed layout and journal", not field.persist_blocked and layout.center(COOKER).is_equal_approx(Vector2(saved.xy[0],saved.xy[1])) and FileAccess.get_sha256(profile.path_join(field.FieldSave.PRIMARY)) == saved.sha)
	verify("cold process retained stored wood and original purchase", int(field.inventory.stored.wood)==int(saved.wood) and field.inventory.build_order.count(COOKER)==1)
