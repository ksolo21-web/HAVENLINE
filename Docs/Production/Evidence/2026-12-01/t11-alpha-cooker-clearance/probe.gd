extends "res://tests/qa_t11_basic_placement.gd"

func wolf_overlap_at(wolf:Node3D, point:Vector2) -> bool:
	var cooker_shape:CollisionShape3D=field.lakeshore.guard.get_child(0)
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=cooker_shape.shape
	var aim:=cooker_shape.global_transform
	aim.origin+=layout.on_ground(point)-field.lakeshore.guard.global_position
	query.transform=aim
	query.collision_mask=wolf.body.collision_layer
	query.exclude=[field.lakeshore.guard.get_rid()]
	for hit:Dictionary in field.get_world_3d().direct_space_state.intersect_shape(query,128):
		if hit.collider==wolf.body:return true
	return false

func writer(profile:String) -> void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER]:open_site(id)
	field._persist_world()
	field.flush_saves()
	field.set_physics_process(true)
	field.carry.set_physics_process(true)
	for i in 10:await physics_frame
	field.flush_saves()
	var before:Vector2=layout.center(COOKER)
	var journal:String=profile.path_join(field.FieldSave.PRIMARY)
	var before_sha:=FileAccess.get_sha256(journal)
	var encounters=field.encounters
	var raid=encounters.raids
	raid.clock.advance(raid.clock.FIRST_WARNING_AFTER,true,true,func():return "gate-south")
	raid.clock.begin_attack()
	encounters.serial+=1
	var spot:Vector3=layout.on_ground(Vector2(7.15,2.75))
	var wolf:Node3D=encounters._add(spot,true,encounters.serial,spot,true)
	wolf.rotation.y=0.0
	verify("native fixture registers a valid live raid member",wolf.spawn_id>0 and raid.clock.phase=="attack")
	field.set_physics_process(false)
	await physics_frame
	await physics_frame
	verify("real alpha body is clear at the farther control point",wolf.body!=null and not wolf_overlap_at(wolf,DEST))
	wolf.global_position=layout.on_ground(Vector2(6.66,2.75))
	await physics_frame
	await physics_frame
	verify("projected native cooker box overlaps the real off-center alpha torso",wolf_overlap_at(wolf,DEST))
	wolf.global_position=layout.on_ground(Vector2(7.15,2.75))
	await physics_frame
	await physics_frame
	field.set_physics_process(true)
	key(KEY_L)
	verify("normal Camp Move touch preview accepted",layout.active and preview_cooker())
	tap(layout.overlay.place.get_global_rect().get_center())
	verify("confirmation queues and does not submit or move synchronously",layout.placement_pending() and not layout.placement_submitted and layout.center(COOKER)==before and FileAccess.get_sha256(journal)==before_sha)
	var occupy:bool="--occupied" in OS.get_cmdline_user_args()
	var baseline:bool="--baseline" in OS.get_cmdline_user_args()
	if occupy:
		wolf.global_position=layout.on_ground(Vector2(6.66,2.75))
		verify("alpha-specific check at admission boundary matches test version",(layout.reason(COOKER,DEST)!="") != baseline)
	# Flush before advancing simulation; observes the real capture/write seam,
	# without letting actor or cargo AI alter the requested fixture.
	field.flush_saves()
	var expected:=before if occupy and not baseline else DEST
	verify("placement terminates normally and did not charge again",not layout.placement_pending() and not field.persist_blocked and field.inventory.build_order.count(COOKER)==1)
	verify("center matches expected submit/cancel outcome",layout.center(COOKER).is_equal_approx(expected))
	if occupy and not baseline:
		verify("cancellation preserved bytes and showed live clearance message",FileAccess.get_sha256(journal)==before_sha and layout.active and layout.overlay.hint.is_visible_in_tree() and layout.overlay.hint.text=="Someone is standing here")
		# One more tap at the same control must not bypass the recheck.
		tap(layout.overlay.place.get_global_rect().get_center())
		verify("repeat while occupied is still denied without any write",not layout.placement_pending() and FileAccess.get_sha256(journal)==before_sha and layout.center(COOKER)==before)
		if "--retry" in OS.get_cmdline_user_args():
			wolf.global_position=layout.on_ground(Vector2(7.15,2.75))
			verify("new preview admitted after the destination clears",preview_cooker())
			tap(layout.overlay.place.get_global_rect().get_center())
			field.flush_saves()
			verify("reconfirmed move writes once without a second purchase",not field.persist_blocked and not layout.placement_pending() and layout.center(COOKER)==DEST and FileAccess.get_sha256(journal)!=before_sha and field.inventory.build_order.count(COOKER)==1)
			expected=DEST
	else:
		verify("durable move changed bytes",FileAccess.get_sha256(journal)!=before_sha)
	field.enemies.erase(wolf)
	wolf.queue_free()
	report={"xy":[expected.x,expected.y],"sha":FileAccess.get_sha256(journal),"occupy":occupy,"baseline":baseline}
	var f:=FileAccess.open(profile.path_join("occupant.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(report))
	f.close()

func placement_cold(profile:String) -> void:
	report=JSON.parse_string(FileAccess.get_file_as_string(profile.path_join("occupant.json")))
	verify("fresh process opens the same cooker position and receipt",not field.persist_blocked and field.inventory.build_order.count(COOKER)==1 and layout.center(COOKER).is_equal_approx(Vector2(report.xy[0],report.xy[1])) and FileAccess.get_sha256(profile.path_join(field.FieldSave.PRIMARY))==report.sha)
