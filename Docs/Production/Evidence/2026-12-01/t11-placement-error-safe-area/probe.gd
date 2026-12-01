extends "res://tests/qa_t11_basic_placement.gd"

func writer(profile:String) -> void:
	root.content_scale_size=Vector2i(720,720)
	root.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_EXPAND
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.size=Vector2i(360,840)
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER]:open_site(id)
	field._persist_world()
	field.flush_saves()
	var fault:bool="--fault" in OS.get_cmdline_user_args()
	for k in ["large_ui","reduced_motion"]:
		if not field.access.values[k]: field.change_accessibility(k)
	verify("large UI and reduced motion kept active",field.access.values.large_ui and field.access.values.reduced_motion and is_equal_approx(root.content_scale_factor,1.15))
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
		var hud=field.opening_hud
		var fits:Array=[]
		for view:Vector2i in [Vector2i(360,840),Vector2i(720,840),Vector2i(360,840)]:
			root.size=view
			for i in 5:await process_frame
			var safe:Rect2=hud._safe_rect()
			var msg:Label=hud.prompt
			var card:Rect2=hud.objective.get_global_rect()
			var text_rect:=msg.get_global_rect()
			var text_fits:bool=safe.grow(.5).encloses(card) and card.grow(.5).encloses(text_rect) and msg.get_line_count()==msg.get_visible_line_count() and msg.is_visible_in_tree()
			verify("error layout sample %d fits within camp card and logical safe area"%fits.size(),text_fits)
			verify("error layout sample %d keeps original status and readable wrapped text"%fits.size(),msg.text==result_text and msg.get_line_count()>=2 and hud.objective.accessibility_live==AccessibilityServer.LIVE_POLITE)
			fits.append({"view":str(view),"safe":str(safe),"card":str(card),"label":str(text_rect),"lines":msg.get_line_count(),"visible_lines":msg.get_visible_line_count(),"fit":text_fits})
		print("ERROR_FIT ",JSON.stringify(fits))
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
