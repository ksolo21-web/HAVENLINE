extends "res://tests/field_route.gd"

const Opening=preload("res://field_opening.tscn")
var socket:=StreamPeerTCP.new()
var rows: Array=[]
var frames:=0

func pinch() -> void:
	var c=Vector2(root.size)*Vector2(.58,.46)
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

func run()->void:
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
	var adaptive=OS.get_environment("CROWD_ACCESS")=="1"
	if adaptive:
		for key in ["large_ui","reduced_motion","captions"]:
			if not field.access.values[key]:assert(field.change_accessibility(key))
	var token:=0
	for id in ["center_hearth", "expansion_1","storage_wood"]:
		var bill: Dictionary=field.inventory.remaining(id)
		for kind in bill:
			for k in bill[kind]:
				token+=1
				field.inventory.collect("paid-fixture-%d"%token,kind)
				field.inventory.payment(id,kind,false)
		field._finish_purchase(id)
		field._apply_hearth(true,false)
		field.reveal_countdown=-1.
	for pair in [["wood",22],["stone",12],["metal",3],["slate",2],["coal",2],["meat",1]]:
		for i in pair[1]:
			token+=1
			field.inventory.collect("carry-fixture-%d"%token,pair[0])
	field.carry.sync()
	var start_balances=field.inventory.carried.duplicate()
	var center:=Vector3(-6,0,3)
	var stone=field.resource_rock
	if not is_instance_valid(stone):
		stone=field.add_resource_source("critic-stone","stone",Vector2(-6,3))
	center=stone.global_position
	var home=center+Vector3(-1.9,0,1.6)
	field.actor.global_position=home
	camera.global_position=home+field.camera_follow_offset
	field.character_kit.rest()
	origin=Vector2(72,root.get_visible_rect().size.y*.69)
	if adaptive:pinch()
	var wolf=field.encounters._add(home+Vector3(-4,0.,1),false,854,home+Vector3(-4,0,1))
	var target=center+Vector3(-1.12,0,.66)
	var first=field.events.size()
	var h=field.opening_hud
	for i in 300:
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
		if port:
			RenderingServer.force_draw(false,1./60.)
			var image=root.get_texture().get_image()
			image.convert(Image.FORMAT_RGB8)
			assert(socket.put_data(image.get_data())==OK)
		frames+=1
	steer(Vector2.ZERO)
	if port:socket.disconnect_from_host()
	print("CROWD ",JSON.stringify({"frames":frames,"adaptive":adaptive,"viewport":str(root.get_visible_rect().size),"staged_carry":start_balances,"final_carry":field.inventory.carried,"built":field.inventory.build_order,"events":field.events.slice(first),"rows":rows}))
	quit()
