extends "res://tests/qa_camp_layout.gd"

func bounds_probe(label: String, selected: bool) -> void:
	var hud=layout.overlay
	var safe: Rect2=field.opening_hud._safe_rect()
	var target: float=field.opening_hud.min_touch_canvas()
	var active: Array = [hud.done,hud.rail,hud.tray]
	if selected: active.append_array([hud.back,hud.place])
	for node in active:
		verify(label+" "+node.name+" within safe rect", safe.grow(.1).encloses(node.get_global_rect()) and node.visible)
	for button in [hud.done,hud.back,hud.place]:
		if button.visible:
			verify(label+" "+button.text+" touch target", minf(button.size.x,button.size.y)>=target-.001)
	verify(label+" heading and Done do not overlap", not hud.rail.get_global_rect().intersects(hud.done.get_global_rect()))
	verify(label+" actions do not overlap", not selected or not hud.back.get_global_rect().intersects(hud.place.get_global_rect()))
	verify(label+" hint fits its tray", hud.tray.get_global_rect().grow(.1).encloses(hud.hint.get_global_rect()) and hud.hint.get_minimum_size().x<=hud.hint.size.x+.1)

func key(code: Key, shift:=false) -> void:
	var event:=InputEventKey.new()
	event.physical_keycode=code
	event.shift_pressed=shift
	event.pressed=true
	root.push_input(event,true)
	await physics_frame

func test_case(raster: Vector2i, large: bool) -> void:
	root.size=raster
	field.access.values.large_ui=large
	field._apply_hud_scale()
	field.opening_hud.reflow()
	for i in 3: await process_frame
	var name: String="%dx%d %s" % [raster.x,raster.y,"large UI" if large else "default UI"]
	var actual:=root.get_visible_rect().size
	print("ACCESS_RASTER ",name," content=",actual," scale=",root.get_stretch_transform().get_scale()," window=",root.size)
	await open_layout()
	verify(name+" Camp Move pointer route", layout.active)
	bounds_probe(name+" unselected",false)
	var pick: Vector3=layout.on_ground(layout.center(COOKER))+Vector3.UP*float(layout.HEIGHT[COOKER])*.48
	await tap(layout.map_camera.unproject_position(pick))
	verify(name+" selected the cooker with touch",layout.chosen==COOKER)
	var dest:=Vector2(4.75,2.75)
	var home: Vector2=layout.center(COOKER)
	var ledger: Dictionary=construction_ledger()
	await tap(layout.map_camera.unproject_position(layout.on_ground(dest)))
	verify(name+" valid preview selected",layout.preview_set and layout.candidate_reason.is_empty())
	bounds_probe(name+" preview",true)
	var place:Vector2=layout.overlay.place.get_global_rect().get_center()
	touch(7,place,true)
	field.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	touch(7,place,false)
	await physics_frame
	verify(name+" focus and late release do not commit",layout.center(COOKER)==home and construction_ledger()==ledger and not layout.preview_set and layout.pointer==-2)
	await tap(layout.map_camera.unproject_position(layout.on_ground(dest)))
	place=layout.overlay.place.get_global_rect().get_center()
	touch(7,place,true)
	root.size_changed.emit()
	touch(7,place,false)
	await physics_frame
	verify(name+" resize and late release do not commit",layout.center(COOKER)==home and construction_ledger()==ledger and not layout.preview_set and layout.active and layout.pointer==-2)
	await tap(layout.overlay.done.get_global_rect().get_center())
	verify(name+" Done exits placement",not layout.active)

func run() -> void:
	field=Scene.instantiate()
	root.add_child(field)
	current_scene=field
	camera=field.camera
	layout=field.camp_layout
	await physics_frame
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER]:
		open_site(id)
	field.actor.global_position=Vector3(.65,0,-3.20)
	for i in 30: await physics_frame
	for raster:Vector2i in [Vector2i(360,840),Vector2i(492,546),Vector2i(840,360),Vector2i(768,1024)]:
		for large:bool in [false,true]: await test_case(raster,large)
	await key(KEY_M)
	verify("M opens placement",layout.active)
	verify("Unselected keyboard shortcut is discoverable",layout.overlay.hint.text.contains("Tab"))
	await key(KEY_TAB)
	verify("Tab selects first owned structure",layout.chosen=="center_hearth")
	await key(KEY_TAB,true)
	verify("Shift+Tab wraps to last owned structure",layout.chosen=="north_counter")
	await key(KEY_TAB)
	verify("Tab wraps to first owned structure",layout.chosen=="center_hearth")
	await key(KEY_TAB)
	verify("Tab reaches owned storehouse",layout.chosen=="storage_wood")
	await key(KEY_TAB)
	verify("Tab reaches owned cooker, skipping unowned structures",layout.chosen==COOKER)
	var home:Vector2=layout.center(COOKER)
	var ledger:Dictionary=construction_ledger()
	await key(KEY_ENTER)
	verify("Keyboard Enter does not alter a building without a preview",layout.center(COOKER)==home and layout.chosen==COOKER)
	await key(KEY_DOWN)
	verify("Arrow moves only a preview and explains keyboard controls",layout.preview_set and layout.center(COOKER)==home and construction_ledger()==ledger)
	var reset_goal: Vector2=layout.candidate
	root.size=Vector2i(360,840)
	for i in 3: await process_frame
	await key(KEY_ENTER)
	verify("Actual viewport resize cancels a keyboard preview without committing",layout.active and not layout.preview_set and layout.center(COOKER)==home and layout.candidate!=reset_goal and construction_ledger()==ledger)
	var dest:=Vector2(4.75,2.75)
	var snapped:Vector2=home.snapped(Vector2(.25,.25))
	for i in roundi(absf(dest.x-snapped.x)/.25): await key(KEY_RIGHT if dest.x>snapped.x else KEY_LEFT)
	for i in roundi(absf(dest.y-snapped.y)/.25): await key(KEY_DOWN if dest.y>snapped.y else KEY_UP)
	verify("Keyboard alone reaches the valid cooker destination",layout.candidate==dest and layout.preview_set and layout.candidate_reason.is_empty() and layout.center(COOKER)==home)
	verify("Valid keyboard preview announces Enter to place",layout.overlay.hint.text.contains("Enter"))
	verify("Visible placement actions have accessibility names",layout.overlay.place.accessibility_name=="Place here" and layout.overlay.done.accessibility_name=="Done" and layout.overlay.back.accessibility_name=="Reselect")
	await key(KEY_ENTER)
	verify("Keyboard Enter commits the selected valid preview without spending",layout.center(COOKER)==dest and layout.chosen.is_empty() and construction_ledger()==ledger)
	await key(KEY_ESCAPE)
	verify("Escape exits placement",not layout.active)
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	await Session.drain_field_audio(self,field)
	field.queue_free()
	for i in 4:await process_frame
	print("T11_ACCESS ",JSON.stringify({"checks":checks}))
	quit(int(checks.values().has(false)))
