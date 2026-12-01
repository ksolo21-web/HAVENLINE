extends "res://tests/qa_t11_basic_placement.gd"

func render_steps(n: int) -> void:
	for i in n: await process_frame

func drag(index: int, at: Vector2, delta: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = at
	event.relative = delta
	root.push_input(event, true)

func ownership_clear() -> bool:
	return field.touch_id < 0 and field.trial_camera.fingers.is_empty() and not field.trial_camera.pinching and field.hud_fingers.is_empty()

func writer(_profile: String) -> void:
	root.content_scale_size=Vector2i(720,720)
	root.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_EXPAND
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	var hud:Control=field.opening_hud
	var stick:Control=hud.get_node("MovementThumbstick")
	for id in ["center_hearth","expansion_1","storage_wood"]:open_site(id)
	field.flush_saves()
	var all:Array=[]
	for screen:Array in [["cover",Vector2i(360,840)],["inner",Vector2i(720,840)]]:
		var name_:String=screen[0]
		root.size=screen[1]
		await render_steps(5)
		hud.reflow()
		await render_steps(4)
		var safe:Rect2 = hud._safe_rect()
		for row:Array in [["TL",Vector2(1,1)],["TR",Vector2(-1,1)],["BL",Vector2(1,-1)],["BR",Vector2(-1,-1)]]:
			var label:String=name_+" "+row[0]
			var direction:Vector2=row[1]
			var edge:=Vector2(safe.position.x if direction.x>0 else safe.end.x,safe.position.y if direction.y>0 else safe.end.y)
			var dock=field.opening_hud.camp_dock
			var exact:=edge+direction*6.
			var is_map:bool=field.world_map._can_open_at(exact)
			var is_dock:bool=dock._owns_dock_point(exact)
			verify(label+" exact point has intended UI ownership",is_map==(row[0]=="TR") and is_dock==(row[0] in ["BL","BR"]))
			if is_map or is_dock:
				touch(6,exact,true)
				verify(label+" UI captures without leaking to movement or pinch",field.touch_id<0 and field.trial_camera.fingers.is_empty() and (field.world_map.captured==6 if is_map else dock.finger==6))
				field._release_field_gestures()
				touch(6,exact,false)
				dock.dismiss()
			var inset:=140. if is_map else (110. if is_dock else 6.)
			var origin:=edge+direction*inset
			verify(label+" gameplay origin is outside map and dock hitboxes",not field.world_map._can_open_at(origin) and not dock._owns_dock_point(origin))
			var displacement:=Vector2(1,1).normalized()*84.0
			field.actor.global_position=Vector3(.5,0,1.45)
			field.previous_dry_position=field.actor.global_position
			field.actor.velocity=Vector3.ZERO
			var initial:Vector3=field.actor.global_position
			var receipt:=ledger()
			var zoom:float=field.get_zoom_ratio()
			touch(7,origin,true)
			drag(7,origin+displacement,displacement)
			await render_steps(3)
			var admitted:bool=field.touch_id==7 and field.touch_origin.is_equal_approx(origin) and field.touch_now.is_equal_approx(origin+displacement)
			var rim:=Rect2(stick.position-Vector2.ONE*52.,Vector2.ONE*104.)
			var clamped:bool=stick.visible and safe.grow(.001).encloses(rim)
			for i in 10: await physics_frame
			var moved:float=field.actor.global_position.distance_to(initial)
			verify(label+" accepts drag at exact corner origin",admitted)
			verify(label+" keeps joystick fully visible",clamped)
			verify(label+" steers player with no purchase or zoom change",moved>.08 and receipt==ledger() and field.get_zoom_ratio()==zoom)
			field.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
			field.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
			touch(7,origin+displacement,false)
			verify(label+" pause and stale release clear gesture ownership",ownership_clear() and receipt==ledger())
			touch(7,origin,true)
			verify(label+" same touch ID can start a new gesture",field.touch_id==7)
			touch(7,origin,false)
			all.append({"location":label,"window":str(root.size),"logical":str(root.get_visible_rect().size),"sample":str(origin),"accepted":admitted,"rim":str(rim),"safe":str(safe),"moved_m":moved,"exact_zone":"map" if is_map else ("dock" if is_dock else "gameplay")})
		# Control the world origin and push direction independently of where
		# the touch began. An obstructed direction must not look like a dead corner.
		var direction_results:Dictionary={}
		for point:Array in [["center",safe.get_center()],["corner",Vector2(safe.position.x+110.,safe.end.y-110.)]]:
			field.actor.global_position=Vector3(.5,0,1.45)
			field.previous_dry_position=field.actor.global_position
			field.actor.velocity=Vector3.ZERO
			var initial:Vector3=field.actor.global_position
			var origin:Vector2=point[1]
			var displacement:=Vector2(1,-1).normalized()*84.
			touch(9,origin,true)
			drag(9,origin+displacement,displacement)
			verify(name_+" direction control accepted at "+point[0],field.touch_id==9 and field.touch_now.is_equal_approx(origin+displacement))
			for i in 10: await physics_frame
			direction_results[point[0]]=field.actor.global_position.distance_to(initial)
			touch(9,origin+displacement,false)
		verify(name_+" center and bottom-left yield equivalent travel for the same drag",absf(direction_results.center-direction_results.corner)<.02)
		all.append({"location":name_+" same-direction control","travel_m":direction_results})
		verify(name_+" actual viewport persisted during all four checks",root.size==screen[1])
	report={"cases":all}
