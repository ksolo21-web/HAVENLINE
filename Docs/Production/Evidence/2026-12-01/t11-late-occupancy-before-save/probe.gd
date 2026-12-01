extends "res://tests/qa_t11_basic_placement.gd"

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
	key(KEY_L)
	verify("normal Camp Move touch preview accepted",layout.active and preview_cooker())
	tap(layout.overlay.place.get_global_rect().get_center())
	verify("confirmation queues and does not submit or move synchronously",layout.placement_pending() and not layout.placement_submitted and layout.center(COOKER)==before and FileAccess.get_sha256(journal)==before_sha)
	var occupy:bool="--occupied" in OS.get_cmdline_user_args()
	var baseline:bool="--baseline" in OS.get_cmdline_user_args()
	if occupy:
		field.actor.global_position=layout.on_ground(DEST)
		verify("same destination now fails the normal actor clearance check",layout.reason(COOKER,DEST)=="Someone is standing here")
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
			field.actor.global_position=layout.on_ground(Vector2(1.72,1.8))
			verify("new preview admitted after the destination clears",preview_cooker())
			tap(layout.overlay.place.get_global_rect().get_center())
			field.flush_saves()
			verify("reconfirmed move writes once without a second purchase",not field.persist_blocked and not layout.placement_pending() and layout.center(COOKER)==DEST and FileAccess.get_sha256(journal)!=before_sha and field.inventory.build_order.count(COOKER)==1)
			expected=DEST
	else:
		verify("durable move changed bytes",FileAccess.get_sha256(journal)!=before_sha)
	report={"xy":[expected.x,expected.y],"sha":FileAccess.get_sha256(journal),"occupy":occupy,"baseline":baseline}
	var f:=FileAccess.open(profile.path_join("occupant.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(report))
	f.close()

func placement_cold(profile:String) -> void:
	report=JSON.parse_string(FileAccess.get_file_as_string(profile.path_join("occupant.json")))
	verify("fresh process opens the same cooker position and receipt",not field.persist_blocked and field.inventory.build_order.count(COOKER)==1 and layout.center(COOKER).is_equal_approx(Vector2(report.xy[0],report.xy[1])) and FileAccess.get_sha256(profile.path_join(field.FieldSave.PRIMARY))==report.sha)
