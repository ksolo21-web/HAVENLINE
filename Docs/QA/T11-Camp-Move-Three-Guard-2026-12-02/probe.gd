extends "res://tests/qa_t11_basic_placement.gd"

func check_banner(where:String)->void:
	var hud=layout.overlay
	var rect:Rect2=hud.raid_banner.get_global_rect()
	var safe:Rect2=field.opening_hud._safe_rect()
	verify(where+" warning is visible, in bounds and separate from controls",hud.raid_banner.is_visible_in_tree() and safe.encloses(rect) and not rect.intersects(hud.done.get_global_rect()) and not rect.intersects(hud.tray.get_global_rect()) and hud.raid_text.get_minimum_size().x<=rect.size.x)
	verify(where+" banner doesn't capture touches",hud.raid_banner.mouse_filter==Control.MOUSE_FILTER_IGNORE and hud.raid_text.mouse_filter==Control.MOUSE_FILTER_IGNORE)

func writer(_profile:String)->void:
	var previous_quit:bool=quit_on_go_back
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER,"watchtower"]:open_site(id)
	verify("captions enabled",field.change_accessibility("captions"))
	AudioServer.set_bus_mute(0,true)
	field.actor.global_position=Vector3(45,0,0)
	root.size=Vector2i(1080,2520)
	for i in 3:await process_frame
	key(KEY_L)
	var raid=field.encounters.raids
	raid.advance(raid.clock.FIRST_WARNING_AFTER)
	for i in 3:await process_frame
	check_banner("Cover")
	root.size=Vector2i(1968,2184)
	for i in 3:await process_frame
	check_banner("Inner")
	verify("preview valid while raid warning active",preview_cooker())
	var start:Vector2=layout.center(COOKER)
	var before=ledger()
	var point:Vector2=layout.overlay.place.get_global_rect().get_center()
	touch(9,point,true)
	verify("placement is armed",layout.pending_place)
	field.actor.global_position=layout.on_ground(DEST)
	for i in 16: await process_frame
	verify("new obstruction disarms the held Place",not layout.pending_place and layout.overlay.place.disabled and layout.candidate_reason=="Someone is standing here")
	field.actor.global_position=Vector3(45,0,0)
	for i in 16: await process_frame
	verify("same preview becomes valid and warning stays visible",not layout.overlay.place.disabled and layout.overlay.raid_banner.is_visible_in_tree())
	touch(9,point,false)
	verify("obstruction clearance did not revive the stale Place",layout.center(COOKER)==start and ledger()==before)
	point=layout.overlay.place.get_global_rect().get_center()
	touch(10,point,true)
	verify("a fresh Place is armed before Back",layout.pending_place)
	root.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	root.go_back_requested.emit()
	touch(10,point,false)
	for i in 3:await process_frame
	verify("Back closes without abandoning app or moving cooker",not layout.active and layout.center(COOKER)==start and ledger()==before and quit_on_go_back==previous_quit)
	verify("warning hands back to gameplay HUD",not layout.overlay.raid_banner.is_visible_in_tree() and raid.sites.notice.panel.is_visible_in_tree() and raid.clock.phase=="warning")
	field.flush_saves()

func placement_cold(_profile:String)->void:
	verify("cold reopen preserves the original cooker and receipt",not layout.active and layout.center(COOKER)!=DEST and field.inventory.build_order.count(COOKER)==1 and not field.persist_blocked)
	verify("cold reopen retains active warning and captions",field.encounters.raids.clock.phase=="warning" and field.access.values.captions)
