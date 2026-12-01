extends "res://tests/qa_t11_basic_placement.gd"
const SAW := "saw_bench"
const SUPPLY := "supply_conveyors"
const Drain := preload("./drain.gd")

func writer(_profile: String) -> void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER,SAW,SUPPLY]:
		open_site(id)
	supply("wood",2)
	verify("two native receipts enter the raw wood shelf",field.inventory.deposit("wood",1) and field.inventory.deposit("wood",1))
	field.actor.global_position=Vector3(1.15,0,.9)
	field.carry.sync(true)
	field._persist_world()
	var j:Dictionary=field.inventory.settlement
	var belts=field.settlement_loop.conveyors
	var old_xy:Vector2=layout.center(SAW)
	var before:Dictionary=field.inventory.paid.duplicate(true)
	field.carry.set_physics_process(true)
	field.set_physics_process(true)
	for f in 750:
		if j.line_load.wood==1 and j.line_progress.wood>.33: break
		await physics_frame
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	var fraction:float=j.line_progress.wood
	var old_path:PackedVector3Array=belts.paths.wood
	var route_length:float=belts.lengths.wood
	verify("old route holds real cargo plus one undispatched shelf unit",j.line_load.wood==1 and fraction>.33 and fraction<.8 and field.inventory.stored.wood==1 and old_path.size()>1 and route_length>0.)
	if checks.values().has(false): return
	var gate:=Drain.new()
	var lanes:Array[String]=["wood"]
	verify("drain admission pauses only the specified dispatch lane",gate.begin(lanes,0.,12.) and not gate.permits_dispatch("wood") and gate.permits_dispatch("stone") and gate.evaluate(0.,j.line_load,true)=="draining")
	var ticks:=0
	# Drive one native loaded lane, using the same progress/arrival rules
	# as FieldConveyors.advance. Other lanes are not exercised by this seam.
	for tick in 720:
		var outcome:=gate.evaluate(tick/60.,j.line_load,true)
		if outcome!="draining": break
		j.line_progress.wood=minf(1.,float(j.line_progress.wood)+belts.SPEED/(60.*route_length))
		belts.present()
		if j.line_progress.wood>=1.: belts._arrive("wood")
		ticks=tick+1
	verify("original belt delivers the first piece without moving the saw or dispatching the second",not field.persist_blocked and layout.center(SAW)==old_xy and belts.paths.wood==old_path and j.hoppers.wood==1 and j.line_load.wood==0 and field.inventory.stored.wood==1 and j.processed_wood==0)
	verify("ready still refuses redispatch until the caller resolves the move",gate.evaluate(ticks/60.,j.line_load,true)=="ready" and not gate.permits_dispatch("wood"))
	var dest:Vector2=layout._snap(SAW,old_xy+Vector2(1.,0))
	verify("test has the same legal candidate as the prior loaded saw move",layout.reason(SAW,dest).is_empty())
	if checks.values().has(false): return
	key(KEY_L)
	for i in layout.NAMES.size():
		key(KEY_TAB)
		if layout.chosen==SAW: break
	tap(layout.map_camera.unproject_position(layout.on_ground(dest)))
	verify("real move preview targets the saw after the old belt empties",layout.active and layout.chosen==SAW and layout.preview_set and layout.candidate.is_equal_approx(dest))
	if checks.values().has(false): return
	field.save_scheduler.last_start_msec=-1000000
	tap(layout.overlay.place.get_global_rect().get_center())
	field._service_saves()
	for i in 240:
		if not layout.placement_pending(): break
		OS.delay_msec(2)
		await physics_frame
		field._service_saves()
	verify("native placement is acknowledged while next stock stays on its shelf",not layout.placement_pending() and not field.persist_blocked and layout.center(SAW).is_equal_approx(dest) and field.inventory.stored.wood==1 and j.line_load.wood==0 and not gate.permits_dispatch("wood"))
	gate.cancel()
	belts.refresh_paths()
	verify("after acknowledgement the native next dispatch takes the new route",gate.permits_dispatch("wood") and belts.paths.wood!=old_path and belts._launch("wood") and field.inventory.stored.wood==0 and j.line_load.wood==1 and field.inventory.paid==before)
	var stalled:=Drain.new()
	verify("a stalled receiver releases the dispatch hold at the bounded deadline",stalled.begin(lanes,10.,2.) and stalled.evaluate(11.99,{"wood":1},true)=="draining" and stalled.evaluate(12.,{"wood":1},true)=="timed_out" and stalled.permits_dispatch("wood"))
	var changed:=Drain.new()
	verify("changed preview or invalid cargo guard cancels",changed.begin(lanes,1.,2.) and changed.evaluate(1.1,{"wood":1},false)=="canceled" and changed.permits_dispatch("wood") and changed.begin(lanes,1.,2.) and changed.evaluate(1.2,{},true)=="canceled")
	report={"old_route_length_m":route_length,"old_route_remaining_sim_s":ticks/60.,"old_fraction":fraction,"new_route_length_m":belts.lengths.wood,"first_piece_at_machine":j.hoppers.wood,"second_piece_on_new_route":j.line_load.wood}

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
	print("T11_CONVEYOR_DRAIN ",JSON.stringify({"pid":OS.get_process_id(),"checks":checks,"checkpoint":report}))
	quit(1 if checks.is_empty() or checks.values().has(false) else 0)
