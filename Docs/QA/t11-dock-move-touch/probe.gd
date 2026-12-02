extends "res://tests/qa_t11_basic_placement.gd"

func steps(n:int) -> void:
	for i in n: await process_frame

func writer(_profile:String) -> void:
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER]: open_site(id)
	verify("Large UI enabled", field.change_accessibility("large_ui"))
	root.content_scale_size=Vector2i(720,720)
	root.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_EXPAND
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	var dock=field.opening_hud.camp_dock
	var initial:=ledger()
	var start:Vector2=layout.center(COOKER)
	for screen in [Vector2i(360,840),Vector2i(720,840)]:
		root.size=screen
		await steps(5)
		var at:Vector2=dock.tabs.Camp.get_global_rect().get_center()
		tap(at,4)
		await steps(4)
		verify("%s opens Camp with touch"%screen,dock.tab=="Camp" and dock.sheet.visible)
		var item:Button
		for pair in dock.commands:
			if pair[1]=="move": item=pair[0]
		verify("%s Move equipment present in safe area"%screen,is_instance_valid(item) and item.visible and field.opening_hud._safe_rect().grow(.1).encloses(item.get_global_rect()))
		if not is_instance_valid(item):return
		var move_at:=item.get_global_rect().get_center()
		print("BEFORE ", str([screen,dock.tab,dock.finger,dock.sheet.get_global_rect(),move_at,dock._owns_dock_point(move_at),field.camp_active,field.persist_blocked]))
		for pair in dock.commands: print("HIT ",str([pair[1], pair[0].get_global_rect(), pair[0].get_global_rect().has_point(move_at)]))
		print("CLOSE ",dock.close.get_global_rect())
		touch(4,move_at,true)
		print("AFTER ", str([dock.tab,dock.finger,layout.pointer,layout.active,field.world_map.expanded]))
		verify("%s native dock touch opens layout and releases dock ownership"%screen,layout.active and dock.finger==-2 and layout.pointer==-2)
		touch(4,move_at,false)
		verify("%s opening release does not preview, move or spend"%screen,layout.active and not layout.preview_set and layout.center(COOKER)==start and ledger()==initial)
		tap(layout.overlay.done.get_global_rect().get_center(),5)
		verify("%s Done closes and old finger is not retained"%screen,not layout.active and dock.finger==-2)
		await steps(2)
		var next_at:Vector2=dock.tabs.Camp.get_global_rect().get_center()
		tap(next_at,6)
		verify("%s a new finger can reopen Camp"%screen,dock.tab=="Camp" and dock.sheet.visible)
		tap(dock.close.get_global_rect().get_center(),6)
		verify("%s dock close restores gameplay without charging"%screen,dock.tab=="" and ledger()==initial)
