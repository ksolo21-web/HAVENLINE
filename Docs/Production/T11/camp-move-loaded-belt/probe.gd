extends "res://tests/qa_t11_basic_placement.gd"

const SAW := "saw_bench"
const SUPPLY := "supply_conveyors"
const Store := preload("res://field_save.gd")

func writer(profile: String) -> void:
	field.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER,SAW,SUPPLY]:
		open_site(id)
	supply("wood",1)
	verify("one native receipt provides sole raw input",field.inventory.deposit("wood",1))
	field.actor.global_position=Vector3(1.15,0,.9)
	field.carry.sync(true)
	field._persist_world()
	var j:Dictionary=field.inventory.settlement
	var belts=field.settlement_loop.conveyors
	var before:Dictionary=field.inventory.paid.duplicate(true)
	var old_xy:Vector2=layout.center(SAW)
	field.set_physics_process(true)
	for f in 750:
		if j.line_load.wood==1 and j.line_progress.wood>.33: break
		await physics_frame
	verify("genuine timber is on the moving belt before opening Camp Move",j.line_load.wood==1 and j.line_progress.wood>.33 and j.line_progress.wood<.80 and field.inventory.stored.wood==0 and j.processed_wood==0)
	var old_path:PackedVector3Array=belts.paths.get("wood",PackedVector3Array())
	var old_port:Vector3=field.processors.input_position("wood")
	print("PORT_STATE ",old_path.size()," old ",old_port," tail ",old_path[-1] if not old_path.is_empty() else Vector3.INF," owned ",field.inventory.complete(SAW)," ",field.inventory.complete(SUPPLY))
	verify("paid saw and supply belt expose the original working port",field.inventory.complete(SAW) and field.inventory.complete(SUPPLY) and not old_path.is_empty() and old_path[-1].distance_to(old_port)<.001)
	var dest:=Vector2.INF
	for offset in [Vector2(1.,0),Vector2(0,1.5),Vector2(2.25,1.5),Vector2(1.5,3.),Vector2(3.,5.),Vector2(7.,10.)]:
		var grid:Vector2=layout._snap(SAW,old_xy+offset)
		if layout.reason(SAW,grid).is_empty():
			dest=grid
			break
	verify("a legal saw move exists with all paid systems on",dest.is_finite())
	if checks.values().has(false): return
	key(KEY_L)
	for i in layout.NAMES.size():
		key(KEY_TAB)
		if layout.chosen==SAW: break
	tap(layout.map_camera.unproject_position(layout.on_ground(dest)))
	print("PREVIEW ",layout.active," ",layout.chosen," ",layout.candidate," expected ",dest," original ",old_xy," why ",layout.candidate_reason)
	verify("actual Camp Move modal previews new saw footprint",layout.chosen==SAW and layout.preview_set and layout.candidate.is_equal_approx(dest) and layout.candidate_reason.is_empty())
	if checks.values().has(false): return
	var progress:float=j.line_progress.wood
	var old_routes:int=layout.route_revision
	var time:float=field.simulation_time
	var primary:=profile.path_join(Store.PRIMARY)
	var forced:bool="--fault" in OS.get_cmdline_user_args()
	var lock:=profile.path_join(Store.LOCK)
	var marker_path:=lock.path_join("owner-%d"%OS.get_process_id())
	# Flush the exact pre-move belt checkpoint, then force the optional competing lock.
	field.flush_saves()
	var original_hash:=FileAccess.get_sha256(primary)
	if forced:
		if DirAccess.make_dir_absolute(lock)!=OK:
			verify("disposable lock created",false)
			return
		var marker:=FileAccess.open(marker_path,FileAccess.WRITE)
		if marker==null:
			verify("disposable lock marker written",false)
			return
		marker.close()
	field.save_scheduler.last_start_msec=-1000000
	tap(layout.overlay.place.get_global_rect().get_center())
	verify("released touch queues the move but leaves the existing loaded belt in place",layout.placement_pending() and layout.center(SAW)==old_xy and j.line_load.wood==1 and is_equal_approx(j.line_progress.wood,progress) and belts.paths.wood==old_path)
	field._service_saves()
	verify("native write is in flight before any saw, belt or simulation time changes",field.save_scheduler.busy() and layout.placement_pending() and j.line_load.wood==1 and is_equal_approx(j.line_progress.wood,progress) and field.simulation_time==time)
	for i in 2600:
		if not layout.placement_pending(): break
		OS.delay_msec(1)
		await physics_frame
	verify("no simulation tick or cargo advance occurs during the save",not layout.placement_pending() and field.simulation_time==time and is_equal_approx(j.line_progress.wood,progress))
	if forced:
		var restored:Dictionary=field.inventory.settlement
		verify("failed move retains old saw, exact belt fraction and journal bytes",field.persist_blocked and layout.center(SAW)==old_xy and layout.route_revision==old_routes and restored.line_load.wood==1 and is_equal_approx(restored.line_progress.wood,progress) and FileAccess.get_sha256(primary)==original_hash)
		DirAccess.remove_absolute(marker_path)
		DirAccess.remove_absolute(lock)
	else:
		await physics_frame
		var new_port:Vector3=field.processors.input_position("wood")
		var new_path:PackedVector3Array=belts.paths.wood
		verify("authorized saved move retargets the live belt while retaining its load",layout.center(SAW).is_equal_approx(dest) and layout.route_revision>old_routes and new_port.distance_to(old_port)>.25 and not new_path.is_empty() and new_path[-1].distance_to(new_port)<.001 and j.line_load.wood==1)
		for i in 4400:
			if j.product_store.planks==1: break
			await physics_frame
		verify("the same wood load arrives and produces exactly one banked plank",j.product_store.planks==1 and j.processed_wood==1 and j.line_load.wood==0 and j.line_load.planks==0 and field.inventory.stored.wood==0 and j.hoppers.wood==0 and field.inventory.paid==before)
		field.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	var want:Vector2=old_xy if forced else dest
	report={"xy":[want.x,want.y],"progress_at_confirmation":progress,"forced":forced,"sha":FileAccess.get_sha256(primary)}
	var f:=FileAccess.open(profile.path_join("saw-belt.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(report))
	f.close()

func placement_cold(profile: String) -> void:
	var path:=profile.path_join("saw-belt.json")
	if not FileAccess.file_exists(path):
		verify("writer reached a complete proof",false)
		return
	report=JSON.parse_string(FileAccess.get_file_as_string(path))
	var j:Dictionary=field.inventory.settlement
	verify("cold scene and bytes match the durable saw location with one build receipt",not field.persist_blocked and layout.center(SAW).is_equal_approx(Vector2(report.xy[0],report.xy[1])) and field.inventory.build_order.count(SAW)==1 and FileAccess.get_sha256(profile.path_join(Store.PRIMARY))==report.sha)
	verify("cold scene matches either one saved plank or the exact pre-move load",j.line_load.wood==int(report.forced) and j.product_store.planks==int(not report.forced) and j.processed_wood==int(not report.forced) and (not report.forced or absf(j.line_progress.wood-report.progress_at_confirmation)<.0001))
