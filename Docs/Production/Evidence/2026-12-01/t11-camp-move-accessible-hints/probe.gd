extends "res://tests/qa_t11_basic_placement.gd"

func steps(n:int) -> void:
	for i in n:await process_frame

func native_status(mode:String, screen:Vector2i) -> Dictionary:
	var panel=layout.overlay
	var safe:Rect2=field.opening_hud._safe_rect()
	var scale:Vector2=root.get_stretch_transform().get_scale().abs()
	var controls:Dictionary={}
	for name_ in ["done","back","place","hint"]:
		var c:Control=panel.get(name_)
		if not c.visible:continue
		var r:=c.get_global_rect()
		controls[name_]={"rect":str(r),"inside":safe.grow(.1).encloses(r),"physical_wh":[r.size.x*scale.x,r.size.y*scale.y],"text":c.text,"accessible_name":c.accessibility_name,"live":int(c.accessibility_live)}
	var intersections:Array=[]
	var names:=controls.keys()
	for i in names.size():
		for j in range(i+1,names.size()):
			if panel.get(names[i]).get_global_rect().intersects(panel.get(names[j]).get_global_rect()):intersections.append([names[i],names[j]])
	return {"mode":mode,"pixel_size":str(screen),"scale":[scale.x,scale.y],"safe":str(safe),"controls":controls,"overlaps":intersections,"caption_live":field.opening_hud.event_caption.accessibility_live}

func writer(_profile:String) -> void:
	root.content_scale_size=Vector2i(720,720)
	root.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_EXPAND
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER]:open_site(id)
	verify("native settings enable large UI, captions and reduced motion",field.change_accessibility("large_ui") and field.change_accessibility("captions") and field.change_accessibility("reduced_motion") and is_equal_approx(root.content_scale_factor,1.15))
	field._event("raid_warning",field.actor.global_position,"boss_arrival")
	await steps(3)
	verify("gameplay captions supply positive live-region control",is_instance_valid(field.opening_hud.event_caption) and field.opening_hud.event_caption.accessibility_live==AccessibilityServer.LIVE_POLITE)
	var entries:Array=[]
	for screen:Vector2i in [Vector2i(360,840),Vector2i(720,840)]:
		root.size=screen
		await steps(5)
		key(KEY_L)
		verify("%s Camp Move opens and valid preview selects real cooker"%screen,layout.active and preview_cooker())
		await steps(2)
		var positive:=native_status("valid",screen)
		entries.append(positive)
		var panel=layout.overlay
		verify("%s valid placement offers named buttons"%screen,panel.place.visible and not panel.place.disabled and panel.place.accessibility_name=="Place here")
		var blocked_at:Vector2=layout.center("center_hearth")
		tap(layout.map_camera.unproject_position(layout.on_ground(blocked_at)))
		await steps(2)
		var reject:=native_status("invalid",screen)
		entries.append(reject)
		verify("%s invalid placement visible reason disables placement"%screen,layout.preview_set and not layout.candidate_reason.is_empty() and panel.place.disabled and panel.hint.text==layout.candidate_reason and panel.hint.accessibility_name==panel.hint.text)
		print("MOVE_A11Y ",JSON.stringify([positive,reject]))
		key(KEY_ESCAPE)
		verify("%s escape closes without moving or spending"%screen,not layout.active and layout.center(COOKER)!=DEST and field.inventory.build_order.count(COOKER)==1)
	report={"viewports":entries,"window_scale":root.content_scale_factor,"headless":true}
