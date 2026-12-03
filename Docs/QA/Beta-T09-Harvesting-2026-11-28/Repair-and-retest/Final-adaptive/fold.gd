extends "res://tests/field_route.gd"

const Opening=preload("res://field_opening.tscn")
var socket:=StreamPeerTCP.new()
var rows: Array=[]
var frames:=0
var folds:=[]
var layout_samples:=[]

func pinch() -> void:
	var c=root.get_visible_rect().size*Vector2(.58,.46)
	for id in 2:
		var press=InputEventScreenTouch.new()
		press.index=10+id
		press.position=c+Vector2.RIGHT*(1 if id else -1)*30.
		press.pressed=true
		field._input(press)
	for id in 2:
		var drag=InputEventScreenDrag.new()
		drag.index=10+id
		drag.position=c+Vector2.RIGHT*(1 if id else -1)*60.
		field._input(drag)
	for id in 2:
		var lift=InputEventScreenTouch.new()
		lift.index=10+id
		lift.position=c
		field._input(lift)

func press_move() -> void:
	origin=root.get_visible_rect().size*Vector2(.18,.69)
	steer(Vector2(.29,.08))

func switch_display(next: Vector2i, at_tick: int) -> void:
	if touch_held:steer(Vector2.ZERO)
	press_move()
	var id_before: int=field.touch_id
	var previous: Vector2i=root.size
	var old_origin=origin
	var focus_before=field.opening_hud.objective.accessibility_name
	root.size=next
	await process_frame
	await process_frame
	var released: bool=field.touch_id==-1 and field.trial_camera.fingers.is_empty()
	var abandoned=InputEventScreenDrag.new()
	abandoned.index=0
	abandoned.position=old_origin+Vector2.RIGHT*50.
	abandoned.relative=Vector2.RIGHT*50.
	root.push_input(abandoned,true)
	var drag_ignored: bool=field.touch_id==-1
	touch_held=false
	last_input=Vector2.ZERO
	press_move()
	var reacquired: int=field.touch_id
	folds.append({"tick":at_tick,"before_pixels":str(previous),"after_pixels":str(root.size),"initial_touch":id_before,"released":released,"stray_drag_ignored":drag_ignored,"new_touch":reacquired,"zoom":field.get_zoom_ratio(),"focus_before":focus_before,"focus_after":field.opening_hud.objective.accessibility_name,"threat":field.opening_hud.nearby_threat})
	steer(Vector2.ZERO)

func layout_receipt(i: int, wolf, center: Vector3) -> Dictionary:
	var hud=field.opening_hud
	var safe: Rect2=hud._safe_rect()
	var rects={}
	var outside=[]
	for ctl in [hud.plate,hud.objective,hud.camp_dock.nav,hud.camp_dock.build,hud.quality,hud.health_text,hud.threat_text,hud.event_caption,hud.get_node_or_null("HomeCompass")]:
		if not is_instance_valid(ctl) or not ctl.is_visible_in_tree(): continue
		var box: Rect2=ctl.get_global_rect()
		# The quality button includes transparent touch extensions beyond its painted tile.
		if ctl==hud.quality:box=field.field_camera.quality_plate(ctl)
		rects[ctl.name]=str(box)
		if not safe.grow(5.).encloses(box):outside.append(ctl.name)
	var controls=[hud.plate,hud.objective,hud.camp_dock.nav,hud.camp_dock.build,hud.get_node_or_null("HomeCompass")]
	var occlusion={}
	for item in [["lead",field.actor.global_position+Vector3.UP],["quarry",center+Vector3.UP],["wolf",wolf.global_position+Vector3.UP*.6 if is_instance_valid(wolf) else Vector3.INF]]:
		if not item[1].is_finite(): continue
		var projected: Vector2=camera.unproject_position(item[1])
		var covered=[]
		for ctl in controls:
			if is_instance_valid(ctl) and ctl.is_visible_in_tree() and ctl.get_global_rect().has_point(projected):covered.append(ctl.name)
		if not safe.has_point(projected):covered.append("outside")
		occlusion[item[0]]=covered
	return {"tick":i,"raster":str(root.size),"safe":str(safe),"visible_controls":rects,"outside_safe":outside,"subject_occlusion":occlusion,"tab":hud.camp_dock.tab,"objective":hud.objective.accessibility_name}

func run()->void:
	root.size=Vector2i(450,800)
	await process_frame
	var port=OS.get_environment("CROWD_PORT").to_int()
	if port:
		socket.connect_to_host("127.0.0.1",port)
		for i in 120:
			socket.poll()
			if socket.get_status()==StreamPeerTCP.STATUS_CONNECTED:break
			OS.delay_msec(10)
		assert(socket.get_status()==StreamPeerTCP.STATUS_CONNECTED)
	field=Opening.instantiate()
	root.add_child(field)
	current_scene=field
	camera=field.camera
	for i in 12:await physics_frame
	for enemy in field.enemies.duplicate():field.encounters._remove(enemy)
	field.encounters.remaining=360
	var adaptive=true
	if adaptive:
		for key in ["large_ui","reduced_motion","captions"]:
			if not field.access.values[key]:assert(field.change_accessibility(key))
	var center:=Vector3(-6,0,3)
	var stone=field.resource_rock
	if not is_instance_valid(stone):
		stone=field.add_resource_source("critic-stone","stone",Vector2(-6,3))
	center=stone.global_position
	var home=center+Vector3(1.8,0,-1.8)
	field.actor.global_position=home
	camera.global_position=home+field.camera_follow_offset
	field.character_kit.rest()
	origin=Vector2(72,root.get_visible_rect().size.y*.69)
	if adaptive:pinch()
	var wolf=field.encounters._add(home+Vector3(4,.0,2),false,854,home+Vector3(4,0,2))
	var target=center+Vector3(.85,0,-.85)
	var first=field.events.size()
	var h=field.opening_hud
	for i in 196:
		if i==22:await switch_display(Vector2i(600,600),i)
		if i==54:await switch_display(Vector2i(800,450),i)
		if i==86:await switch_display(Vector2i(450,800),i)
		if i<145:move_to([target.x,target.z],.13)
		elif i<240:
			for drop in field.drops.values():
				move_to([drop.at.x,drop.at.z],.13)
				break
		else:steer(Vector2.ZERO)
		await physics_frame
		await process_frame
		if i%4!=0:continue
		var wp=Vector3.ZERO
		if is_instance_valid(wolf):wp=wolf.global_position
		rows.append([i,field.player_hp,stone.strikes if is_instance_valid(stone) else -1,h.threat_chip.visible,h.damage_text.visible,h.objective.accessibility_name,field.inventory.carried.stone,field.inventory.carried.meat,field.get_zoom_ratio(),str(camera.unproject_position(field.actor.global_position+Vector3.UP)),str(camera.unproject_position(center+Vector3.UP)),str(camera.unproject_position(wp+Vector3.UP*.6)),h.camp_dock.tab])
		layout_samples.append(layout_receipt(i,wolf,center))
		if port:
			RenderingServer.force_draw(false,1./60.)
			var image=root.get_texture().get_image()
			image.convert(Image.FORMAT_RGB8)
			var mat=Image.create_empty(800,800,false,Image.FORMAT_RGB8)
			mat.fill(Color("#111820"))
			mat.blit_rect(image,Rect2i(Vector2i.ZERO,image.get_size()),(Vector2i(800,800)-image.get_size())/2)
			assert(socket.put_data(mat.get_data())==OK)
		frames+=1
	steer(Vector2.ZERO)
	if port:socket.disconnect_from_host()
	print("CROWD ",JSON.stringify({"frames":frames,"adaptive":adaptive,"folds":folds,"layout_samples":layout_samples,"settings":field.access.values.duplicate(),"viewport":str(root.get_visible_rect().size),"events":field.events.slice(first),"rows":rows}))
	quit()
