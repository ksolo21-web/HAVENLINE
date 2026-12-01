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
	var unit:Node3D=belts.goods.wood
	var baseline:Array[float]=[]
	for i in 6:
		var initial:=unit.global_position
		await physics_frame
		baseline.append(initial.distance_to(unit.global_position))
	verify("native timber presentation is visible and normally advances each frame",unit.visible and baseline.min()>.001 and baseline.max()<.2)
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
	var before_point:=unit.global_position
	var old_routes:int=layout.route_revision
	var time:float=field.simulation_time
	var primary:=profile.path_join(Store.PRIMARY)
	field.flush_saves()
	var original_hash:=FileAccess.get_sha256(primary)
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
	var new_port:Vector3=field.processors.input_position("wood")
	verify("the committed move updates the native saw input before that timber advances",layout.center(SAW).is_equal_approx(dest) and layout.route_revision>old_routes and new_port.distance_to(old_port)>.25 and j.line_load.wood==1 and is_equal_approx(j.line_progress.wood,progress))
	verify("the actual committed checkpoint has the same in-flight timber and no output yet",not field.persist_blocked and FileAccess.get_sha256(primary)!=original_hash and j.product_store.planks==0 and j.processed_wood==0 and field.inventory.paid==before)
	var in_place:=unit.global_position
	await physics_frame
	var after_point:=unit.global_position
	var next_point:Vector3=belts._sample("wood",j.line_progress.wood)
	var old_projection:Vector2=camera.unproject_position(in_place)
	var new_projection:Vector2=camera.unproject_position(after_point)
	verify("live wood node stays on the old route while save is pending",before_point.distance_to(in_place)<.00001)
	verify("first resumed frame places the same visible wood node on the new route",unit.visible and after_point.distance_to(next_point)<.001 and j.line_load.wood==1 and j.line_progress.wood>progress)
	var jump:=in_place.distance_to(after_point)
	verify("transition samples and control use the same actual world-space node",jump>0. and jump<10. and baseline.size()==6)
	report={"normal_step_m":baseline,"first_step_after_move_m":jump,"relative_to_max_normal":jump/float(baseline.max()),
		"camera_delta_logical_px":old_projection.distance_to(new_projection),"viewport":[root.size.x,root.size.y],
		"old_cargo":[in_place.x,in_place.y,in_place.z],"new_cargo":[after_point.x,after_point.y,after_point.z],
		"old_saw":[old_xy.x,old_xy.y],"new_saw":[dest.x,dest.y],"before_fraction":progress,"after_fraction":j.line_progress.wood}
func run() -> void:
	var args:=OS.get_cmdline_user_args()
	var profile:=Session.Profile.new()
	if not profile.configure(args):
		quit(2)
		return
	field=Scene.instantiate()
	root.add_child(field)
	current_scene=field
	camera=field.camera
	layout=field.camp_layout
	await physics_frame
	await writer(profile._dir)
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	await Session.drain_field_audio(self,field)
	field.queue_free()
	for i in 4: await process_frame
	print("T11_MOVED_BELT_SCREEN ",JSON.stringify({"pid":OS.get_process_id(),"checks":checks,"checkpoint":report}))
	quit(1 if checks.is_empty() or checks.values().has(false) else 0)
