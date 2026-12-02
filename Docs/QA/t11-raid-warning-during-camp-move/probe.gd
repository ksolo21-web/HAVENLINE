extends "res://tests/qa_t11_basic_placement.gd"

func writer(_profile:String)->void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER,"watchtower"]:open_site(id)
	verify("caption setting is enabled through native preference",field.change_accessibility("captions") and field.access.values.captions)
	AudioServer.set_bus_mute(0,true)
	verify("test explicitly mutes the audio output",AudioServer.is_bus_mute(0))
	field.actor.global_position=Vector3(45,0,0)
	key(KEY_L)
	verify("Camp Move visible before warning",layout.active and layout.overlay.rail.is_visible_in_tree())
	var raid=field.encounters.raids
	raid.advance(raid.clock.FIRST_WARNING_AFTER)
	var notice=raid.sites.notice
	var caption:Label=field.opening_hud.event_caption
	verify("native raid starts a full warning while Camp Move is open",raid.clock.phase=="warning" and raid.clock.seconds_left==300. and field.events.any(func(e):return e.event=="raid_warning"))
	verify("warning banner and caption are populated",notice.panel.visible and notice.notice.text.begins_with("Raid") and caption.visible and caption.text=="Raid approaching")
	verify("both warning controls are hidden by the parent HUD",not notice.panel.is_visible_in_tree() and not caption.is_visible_in_tree() and not field.opening_hud.visible)
	verify("Camp Move has not changed its visible hint to the warning",layout.overlay.hint.is_visible_in_tree() and not layout.overlay.hint.text.containsn("raid"))
	key(KEY_ESCAPE)
	verify("closing Camp Move immediately reveals the same warning and caption",not layout.active and notice.panel.is_visible_in_tree() and caption.is_visible_in_tree() and raid.clock.seconds_left==300.)
	field.flush_saves()
	report={"warning":notice.notice.text,"caption":caption.text,"camp_move_hint":layout.overlay.hint.text}

func placement_cold(_profile:String)->void:
	var raid=field.encounters.raids
	verify("fresh process restores warning and enabled captions with no raid started",not field.persist_blocked and raid.clock.phase=="warning" and raid.clock.raids_started==0 and field.access.values.captions and not layout.active)
