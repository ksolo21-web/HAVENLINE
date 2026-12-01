extends "res://tests/qa_t11_basic_placement.gd"

# Frozen world except one native stock transaction while the writer runs.
# Proof targets scheduler ordering, not shipping integration.
func writer(profile: String) -> void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER]: open_site(id)
	var accepted := 0
	for i in 5000:
		if field.inventory.collect("async-overlap-wood-%06d" % i, "wood"): accepted += 1
	verify("synthetic receipt history is valid", accepted == 5000 and field.inventory.deposit("wood", accepted))
	field.actor.global_position = Vector3(-.60, 0, 1.8)
	field._persist_world()
	var start: Vector2 = layout.center(COOKER)
	verify("actual modal and legal preview", not field.persist_blocked and field.lakeshore.available)
	key(KEY_L)
	verify("map chooses cooker destination", layout.active and preview_cooker())
	if checks.values().has(false): return

	var scheduler = field.save_scheduler
	var keep_pending := "--keep-pending" in OS.get_cmdline_user_args()
	var trace := {"captures":0,"second_before_apply":false}
	var pending := func() -> Dictionary:
		trace.captures += 1
		var snapshot: Dictionary = field._capture_save()
		if trace.captures == 2:
			trace.second_before_apply = layout.center(COOKER).is_equal_approx(start)
		if trace.captures == 1 or keep_pending:
			snapshot.state.world.layout[COOKER] = [DEST.x, DEST.y]
		return snapshot
	scheduler.last_start_msec = -1000000
	scheduler.request()
	var first: Dictionary = scheduler.poll(pending)
	verify("native writer queued before preview publishes", first.is_empty() and scheduler.busy() and trace.captures==1 and layout.center(COOKER)==start)
	# A second legitimate ledger change arrives while the first task is in flight.
	var prior_wood: int = field.inventory.stored.wood
	verify("second save requested with one genuine additional stock receipt", field.inventory.collect("async-overlap-new-wood", "wood") and field.inventory.deposit("wood", 1))
	scheduler.request()
	scheduler.last_start_msec = -1000000
	var waits := 0
	while first.is_empty() and waits < 3000:
		await process_frame
		OS.delay_msec(1)
		first = scheduler.poll(pending)
	verify("next native capture can start before caller receives first result", not first.is_empty() and scheduler.busy() and trace.captures==2 and trace.second_before_apply)
	verify("first result contains intended move but not later stock", first.get("result",-1)==OK and first.state.world.layout.get(COOKER,[])==[DEST.x,DEST.y] and int(first.state.stored.wood)==prior_wood)
	if checks.values().has(false): return
	verify("live layout may now publish first exact success", layout.restore(first.state.world.layout) and layout.center(COOKER).is_equal_approx(DEST))
	var later: Dictionary = scheduler.flush(pending)
	verify("second result commits later stock once", later.get("result",-1)==OK and int(later.state.stored.wood)==prior_wood+1 and later.state.collected.get("async-overlap-new-wood")=="wood")
	var expected: Vector2 = DEST if keep_pending else start
	var final_layout: Array = later.state.world.layout.get(COOKER,[start.x,start.y])
	verify("second capture either preserves or overwrites first move according to projection", Vector2(final_layout[0],final_layout[1]).is_equal_approx(expected))
	report={"mode":"keep_pending" if keep_pending else "unsafe_control", "xy":[expected.x,expected.y],"visible":[DEST.x,DEST.y],"wood":prior_wood+1,"trace":trace}
	var witness := FileAccess.open(profile.path_join("t11-placement-witness.json"),FileAccess.WRITE)
	witness.store_string(JSON.stringify(report))
	witness.close()

func placement_cold(profile: String) -> void:
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(profile.path_join("t11-placement-witness.json")))
	verify("distinct process proves actual final persistence", not field.persist_blocked and layout.center(COOKER).is_equal_approx(Vector2(saved.xy[0],saved.xy[1])))
	verify("stock and purchase are conserved across overlap", int(field.inventory.stored.wood)==int(saved.wood) and field.inventory.build_order.count(COOKER)==1)
