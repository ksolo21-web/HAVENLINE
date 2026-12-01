extends "res://tests/qa_t11_basic_placement.gd"

func writer(profile:String) -> void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER]:open_site(id)
	field._persist_world()
	field.flush_saves()
	var fault:bool="--fault" in OS.get_cmdline_user_args()
	var caption_requested:bool="--captions-on" in OS.get_cmdline_user_args()
	if field.access.values.captions != caption_requested:
		field.change_accessibility("captions")
	verify("isolated accessibility settings match requested caption mode",field.access.values.captions==caption_requested)
	field.set_physics_process(true)
	field.carry.set_physics_process(true)
	for i in 10:await physics_frame
	field.flush_saves()
	var before_xy:Vector2=layout.center(COOKER)
	var journal:String=profile.path_join(field.FieldSave.PRIMARY)
	var before_sha:=FileAccess.get_sha256(journal)
	key(KEY_L)
	verify("preview real paid cooker",layout.active and preview_cooker())
	var lock:String=profile.path_join(field.FieldSave.LOCK)
	var marker:=lock.path_join("owner-%d"%OS.get_process_id())
	if fault:
		if DirAccess.make_dir_absolute(lock)!=OK:
			verify("unable to set controlled lock",false)
			return
		var f:=FileAccess.open(marker,FileAccess.WRITE)
		if not f:
			verify("unable to set controlled owner",false)
			return
		f.close()
	tap(layout.overlay.place.get_global_rect().get_center())
	verify("polite pending label does not promise a move before a write",layout.placement_pending() and layout.overlay.hint.accessibility_live==AccessibilityServer.LIVE_POLITE and layout.overlay.hint.accessibility_name=="Saving placement…" and layout.center(COOKER)==before_xy and FileAccess.get_sha256(journal)==before_sha)
	field.flush_saves()
	for i in 25:await process_frame
	verify("finished transaction has only one paid cooker",not layout.placement_pending() and field.inventory.build_order.count(COOKER)==1)
	var result_text:=""
	if fault:
		var cue:Label=field.opening_hud.event_caption
		var objective:Control=field.opening_hud.objective
		result_text=objective.accessibility_name
		verify("locked write closes Camp Move and leaves a visible persistent error",field.persist_blocked and not layout.active and objective.is_visible_in_tree() and (result_text.contains("Field progress paused. Save error ") or result_text.contains("Field progress paused. Save error\n")))
		verify("no duplicate transient event caption",not is_instance_valid(cue) or not cue.is_visible_in_tree())
		if "--baseline" in OS.get_cmdline_user_args():
			verify("specific rollback status is hidden and HUD error is not marked live",not layout.overlay.hint.is_visible_in_tree() and not result_text.contains("stayed in place") and objective.accessibility_live==AccessibilityServer.LIVE_OFF)
		else:
			verify("HUD rollback status is present and marked live",not layout.overlay.hint.is_visible_in_tree() and result_text.contains("stayed in place") and objective.accessibility_live==AccessibilityServer.LIVE_POLITE)
		verify("failure neither moved the cooker nor changed the save",layout.center(COOKER)==before_xy and FileAccess.get_sha256(journal)==before_sha)
		DirAccess.remove_absolute(marker)
		DirAccess.remove_absolute(lock)
	else:
		result_text=layout.overlay.hint.accessibility_name
		verify("successful save names the moved station in a visible polite status only after durability",not field.persist_blocked and layout.overlay.hint.visible and result_text=="Cooker moved" and layout.center(COOKER)==DEST and FileAccess.get_sha256(journal)!=before_sha)
		key(KEY_TAB)
		verify("selecting the next item clears stale success",layout.overlay.hint.accessibility_name!=result_text)
	var checkpoint={"xy":[layout.center(COOKER).x,layout.center(COOKER).y],"text":result_text,"sha":FileAccess.get_sha256(journal),"fault":fault}
	report=checkpoint
	var o:=FileAccess.open(profile.path_join("feedback.json"),FileAccess.WRITE)
	o.store_string(JSON.stringify(report))
	o.close()

func placement_cold(profile:String) -> void:
	report=JSON.parse_string(FileAccess.get_file_as_string(profile.path_join("feedback.json")))
	verify("cold process recovers the condition that the status described",not field.persist_blocked and layout.center(COOKER).is_equal_approx(Vector2(report.xy[0],report.xy[1])) and FileAccess.get_sha256(profile.path_join(field.FieldSave.PRIMARY))==report.sha)
