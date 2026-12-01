extends "res://tests/qa_t11_basic_placement.gd"

func writer(profile: String) -> void:
	field.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER]: open_site(id)
	var n:=60000 if "--heavy" in OS.get_cmdline_user_args() else 4000
	for i in n: field.inventory.collect("t11-async-integrated-%07d" % i, "wood")
	verify("synthetic wood receipts banked only as a stress axis",field.inventory.deposit("wood",n))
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
	var from_px := Vector2i(360,840)
	var to_px := Vector2i(720,840)
	root.content_scale_size=Vector2i(720,720)
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_EXPAND
	root.size=from_px
	for i in 4: await process_frame
	var lock_dir:String=profile.path_join(field.FieldSave.LOCK)
	var owner:=lock_dir.path_join("owner-%d" % OS.get_process_id())
	key(KEY_L)
	verify("actual Camp Move preview is ready",layout.active and preview_cooker())
	if checks.values().has(false):return
	var original_button:Vector2=layout.overlay.place.get_global_rect().get_center()
	touch(7,original_button,true)
	verify("pre-fold contact is the real active Place here gesture",layout.pointer==7 and layout.pending_place)
	root.size=to_px
	touch(7,original_button,false)
	verify("resize cancels unconfirmed preview and stale release",not layout.preview_set and layout.pointer==-2 and not layout.placement_pending() and layout.center(COOKER)==start)
	for i in 4: await process_frame
	verify("actual inner viewport keeps a deliberate retry available",root.get_visible_rect().size==Vector2(720,840) and preview_cooker())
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
	# The worker has been submitted; a second resize must cancel only input,
	# not undo the validated save request or accept a second move.
	root.size=from_px
	touch(5,button,false)
	touch(7,original_button,false)
	verify("return to cover keeps the submitted move pending, and recognises no held input",root.get_visible_rect().size==Vector2(720,1680) and layout.placement_pending() and layout.pointer==-2 and layout.center(COOKER)==start and layout.route_revision==route)
	var pausing := Time.get_ticks_usec()
	field.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	var flush_ms:float=(Time.get_ticks_usec()-pausing)/1000.
	var phases:Dictionary=layout.qa_pause_phases.duplicate()
	verify("synchronous result metrics cover the pause without inventing foreground frame time",phases.size()==3 and phases.values().all(func(ms):return ms>=0.) and phases.values().reduce(func(a,b):return a+b,0.)<=flush_ms+.001)
	field.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	touch(5,button,false)
	touch(7,original_button,false)
	verify("resume and old releases did not capture any UI or gameplay touch",layout.pointer==-2 and field.touch_id<0 and field.trial_camera.fingers.is_empty() and field.opening_hud.camp_dock.finger==-2 and field.opening_hud.camp_dock.blocked_dock_contacts.is_empty())
	verify("native result resolved without leaving a pending move",not layout.placement_pending() and not field.save_scheduler.busy())
	var wanted:Vector2=start if fault else DEST
	var shift:Vector3=layout.on_ground(wanted-start)
	print("POSITIONS actual=",layout.center(COOKER)," want=",wanted," input=",field.lakeshore.cooker_input.global_position," expected=",original_input+shift," routes ",route," -> ",layout.route_revision)
	verify("visible model, input and routes match the native result",layout.center(COOKER)==wanted and field.lakeshore.cooker_input.global_position.distance_to(original_input+shift)<.002 and (layout.route_revision==route if fault else layout.route_revision==route+1))
	verify("result preserved the exact outstanding paid ledger",ledger()==before)
	if fault:
		print("FAULT blocked=",field.persist_blocked," bytes=",FileAccess.get_sha256(disk)==hash_before," preview=",layout.preview_set," reason=",layout.candidate_reason," persist=",field.persist_error)
		verify("save rejection preserves journal and signals error without showing success",field.persist_blocked and FileAccess.get_sha256(disk)==hash_before and not layout.preview_set and layout.overlay.hint.text==field.persist_error)
		DirAccess.remove_absolute(owner)
		DirAccess.remove_absolute(lock_dir)
	else:
		verify("successful placement clears preview only after durable write",not field.persist_blocked and FileAccess.get_sha256(disk)!=hash_before and not layout.preview_set and layout.chosen.is_empty())
	report={"xy":[wanted.x,wanted.y],"sha":FileAccess.get_sha256(disk),"fault":fault,"receipt_count":n,"pause_flush_ms":flush_ms,"phases":phases,"viewport_px":[str(from_px),str(to_px),str(from_px)],"input_ms":input_ms,"capture_enqueue_ms":capture_ms,"including_worker_ms":(Time.get_ticks_usec()-started)/1000.,"simulation_seconds":field.simulation_time-start_tick,"wood":field.inventory.stored.wood}
	var out:=FileAccess.open(profile.path_join("t11-placement-witness.json"),FileAccess.WRITE)
	out.store_string(JSON.stringify(report))
	out.close()

func placement_cold(profile: String) -> void:
	report=JSON.parse_string(FileAccess.get_file_as_string(profile.path_join("t11-placement-witness.json")))
	verify("new game process agrees with the journal and visible result",not field.persist_blocked and FileAccess.get_sha256(profile.path_join(field.FieldSave.PRIMARY))==report.sha and layout.center(COOKER).is_equal_approx(Vector2(report.xy[0],report.xy[1])))
	verify("new process keeps original construction receipt and all banked stock",field.inventory.build_order.count(COOKER)==1 and field.inventory.stored.wood==int(report.wood))
