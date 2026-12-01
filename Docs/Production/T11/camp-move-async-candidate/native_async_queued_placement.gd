extends "res://tests/qa_t11_basic_placement.gd"

func writer(profile: String) -> void:
	field.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER]: open_site(id)
	for i in 60000: field.inventory.collect("t11-async-integrated-%07d" % i, "wood")
	verify("60k synthetic wood receipts banked only as a stress axis",field.inventory.deposit("wood",60000))
	field.actor.global_position=Vector3(-.60,0,1.8)
	field._persist_world()
	field.set_physics_process(true)
	for f in 90: await physics_frame
	field.flush_saves()
	var disk: String=profile.path_join(field.FieldSave.PRIMARY)
	var hash_before:=FileAccess.get_sha256(disk)
	var start:Vector2=layout.center(COOKER)
	var route:int=layout.route_revision
	var before:=ledger()
	var original_input:Vector3=field.lakeshore.cooker_input.global_position
	var start_tick:float=field.simulation_time
	var fault:bool="--fault" in OS.get_cmdline_user_args()
	var pause_now:bool="--pause" in OS.get_cmdline_user_args()
	var lock_dir:String=profile.path_join(field.FieldSave.LOCK)
	var owner:=lock_dir.path_join("owner-%d" % OS.get_process_id())
	key(KEY_L)
	verify("actual Camp Move preview is ready",layout.active and preview_cooker())
	if checks.values().has(false):return
	if fault:
		verify("test gets disposable competing journal lock",DirAccess.make_dir_absolute(lock_dir)==OK)
		var marker:=FileAccess.open(owner,FileAccess.WRITE)
		if marker==null:
			verify("competing journal marker",false)
			return
		marker.close()
	# Make this test eligible at once so capture and reply are timed separately.
	field.save_scheduler.last_start_msec=-1000000
	var started:=Time.get_ticks_usec()
	var button:Vector2=layout.overlay.place.get_global_rect().get_center()
	touch(5,button,true)
	verify("touch-down has no placement request",not layout.placement_pending() and layout.center(COOKER)==start)
	touch(5,button,false)
	verify("release enters pending UI without moving or changing the journal",layout.placement_pending() and layout.overlay.place.disabled and layout.overlay.hint.text=="Saving placement…" and layout.center(COOKER)==start and FileAccess.get_sha256(disk)==hash_before)
	var input_ms:float=(Time.get_ticks_usec()-started)/1000.
	key(KEY_ESCAPE)
	key(KEY_ENTER)
	verify("pending preview cannot be closed or resubmitted",layout.active and layout.placement_pending() and field.save_scheduler.requests>0)
	# Call the real service once before waiting for automatic physics polling.
	var enqueue:=Time.get_ticks_usec()
	field._service_saves()
	var capture_ms:float=(Time.get_ticks_usec()-enqueue)/1000.
	verify("the native worker owns one pending move while routes and input are still old",field.save_scheduler.busy() and layout.placement_submitted and layout.center(COOKER)==start and layout.route_revision==route and field.lakeshore.cooker_input.global_position==original_input)
	# Model a later scheduler request while the first worker is in-flight.
	# This dirties the existing native queue, but does not mutate gameplay.
	var first_commit: int = field.save_scheduler.commits_started
	field.save_scheduler.request()
	verify("later native save is queued while first result remains unread",field.save_scheduler.busy() and field.save_scheduler.dirty)
	if pause_now: field.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	for i in 3200:
		if not layout.placement_pending(): break
		OS.delay_msec(1)
		await physics_frame
	verify("native result resolved without leaving a pending move",not layout.placement_pending() and not field.save_scheduler.busy())
	var wanted:Vector2=start if fault else DEST
	var shift:Vector3=layout.on_ground(wanted-start)
	print("POSITIONS actual=",layout.center(COOKER)," want=",wanted," input=",field.lakeshore.cooker_input.global_position," expected=",original_input+shift," routes ",route," -> ",layout.route_revision)
	verify("visible model, input and routes match the native result",layout.center(COOKER)==wanted and field.lakeshore.cooker_input.global_position.distance_to(original_input+shift)<.002 and (layout.route_revision==route if fault else layout.route_revision>route))
	verify("result preserved the exact outstanding paid ledger",ledger()==before)
	if fault:
		print("FAULT blocked=",field.persist_blocked," bytes=",FileAccess.get_sha256(disk)==hash_before," preview=",layout.preview_set," reason=",layout.candidate_reason," persist=",field.persist_error)
		verify("save rejection preserves journal and signals error without showing success",field.persist_blocked and FileAccess.get_sha256(disk)==hash_before and not layout.preview_set and layout.overlay.hint.text==field.persist_error)
		DirAccess.remove_absolute(owner)
		DirAccess.remove_absolute(lock_dir)
	else:
		verify("successful placement clears preview only after durable write",not field.persist_blocked and FileAccess.get_sha256(disk)!=hash_before and not layout.preview_set and layout.chosen.is_empty())
	verify("first completion does not auto-capture the later snapshot",field.save_scheduler.commits_started==first_commit and field.save_scheduler.dirty)
	field.flush_saves()
	verify("delayed native write starts after new layout is published",not field.persist_blocked and field.save_scheduler.commits_started==first_commit+1 and field.last_good.world.layout.get(COOKER)==[DEST.x,DEST.y])
	report={"xy":[wanted.x,wanted.y],"sha":FileAccess.get_sha256(disk),"fault":fault,"pause":pause_now,"input_ms":input_ms,"capture_enqueue_ms":capture_ms,"including_worker_ms":(Time.get_ticks_usec()-started)/1000.,"simulation_seconds":field.simulation_time-start_tick,"wood":field.inventory.stored.wood}
	var out:=FileAccess.open(profile.path_join("t11-placement-witness.json"),FileAccess.WRITE)
	out.store_string(JSON.stringify(report))
	out.close()

func placement_cold(profile: String) -> void:
	report=JSON.parse_string(FileAccess.get_file_as_string(profile.path_join("t11-placement-witness.json")))
	verify("new game process agrees with the journal and visible result",not field.persist_blocked and FileAccess.get_sha256(profile.path_join(field.FieldSave.PRIMARY))==report.sha and layout.center(COOKER).is_equal_approx(Vector2(report.xy[0],report.xy[1])))
	verify("new process keeps original construction receipt and all banked stock",field.inventory.build_order.count(COOKER)==1 and field.inventory.stored.wood==int(report.wood))
