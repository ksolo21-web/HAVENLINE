extends "res://tests/qa_storage_stream.gd"

const FRAME_COUNT := 180
var socket: StreamPeerTCP
var streaming := OS.get_environment("T08_STREAM_PORT") != ""
var destination_counts := {"wood":6,"stone":6,"meat":6}
var states: Array[Dictionary] = []
var first := {"pickup":-1,"deposit":-1,"stock":-1}
var route_ok := false
var frame := 0

func retain(label: String) -> void:
	if not streaming: return
	RenderingServer.force_draw(false,1./60.)
	root.get_texture().get_image().save_jpg(OS.get_environment("T08_OUTPUT").path_join(label+".jpg"),.91)

func run() -> void:
	root.size = Vector2i(960,540)
	field = Scene.instantiate()
	root.add_child(field)
	current_scene = field
	camera = field.camera
	origin = Vector2(root.size)*Vector2(.25,.72)
	for i in 8: await physics_frame
	verify("Native isolated save can write", not field.persist_blocked)
	field.encounters.remaining = 120.
	for wolf in field.enemies.duplicate():
		field.encounters._remove(wolf)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat"]:
		open_site(id)
	var apron: Vector3 = field.depot.APRON
	field.actor.global_position = apron + Vector3(.04,0,4.62)
	for i in 18: await physics_frame
	var drop_origin := apron + Vector3(.04,0,1.47)
	var families := ["wood","stone","meat"]
	for kind_index in families.size():
		var kind: String = families[kind_index]
		for item in 6:
			var offset := Vector3((kind_index-1)*.52+(item%2)*.16,0,(float(item/2)-1)*.25)
			var point: Vector3 = drop_origin+offset
			field._place_drop("t08-demo-%s-%d" % [kind,item],kind,point,point,.13*item,.32)
	var opened: Dictionary = field.inventory.stored.duplicate()
	field.carry.unit_landed.connect(func(kind,where):
		if where == field.carry.STOCK and first.stock < 0:
			first.stock = frame
	)
	if streaming:
		socket = StreamPeerTCP.new()
		verify("Encoder accepts frames",socket.connect_to_host("127.0.0.1",int(OS.get_environment("T08_STREAM_PORT")))==OK)
		while socket.get_status()==StreamPeerTCP.STATUS_CONNECTING:
			await process_frame
			socket.poll()
		verify("Encoder connected",socket.get_status()==StreamPeerTCP.STATUS_CONNECTED)
		retain("01-ground")
	for i in FRAME_COUNT:
		frame = i
		if not route_ok:
			route_ok=move_to([apron.x,apron.z],.16)
		await physics_frame
		await process_frame
		var in_air := []
		for flight in field.carry.flights:
			in_air.append([flight.get("sequence",flight.mesh.get_instance_id()),flight.kind,flight.from,flight.to,flight.units])
			if flight.to == field.carry.HAND and first.pickup < 0:
				first.pickup=i
			elif flight.to == field.carry.STOCK and first.deposit < 0:
				first.deposit=i
		states.append({"frame":i,"actor":pt(field.actor.global_position),"same_camera":camera==root.get_camera_3d(),
			"carried":field.inventory.carried.duplicate(),"stored":field.inventory.stored.duplicate(),
			"ground":field.drops.size(),"transfers":in_air,"context":field.context.selected()})
		if streaming and i%2==0:
			RenderingServer.force_draw(false,1./60.)
			var screenshot := root.get_texture().get_image()
			screenshot.convert(Image.FORMAT_RGB8)
			if socket.put_data(screenshot.get_data())!=OK:
				verify("Full transfer rendered",false)
				break
		if i == first.pickup+5 and first.pickup >= 0:
			retain("02-pickup")
		if i == first.deposit+8 and first.deposit >= 0:
			retain("03-warehouse-delivery")
	steer(Vector2.ZERO)
	if streaming: socket.disconnect_from_host()
	verify("Touch reaches warehouse approach",route_ok and not field.persist_blocked)
	verify("All source packets deposit",field.drops.is_empty() and field.carry.flights.is_empty())
	for kind in families:
		verify("Exact "+kind+" balance",field.inventory.stored[kind]==opened[kind]+destination_counts[kind] and field.inventory.carried[kind]==0)
	verify("Ordered source, actor, and shelf",first.pickup>=0 and first.deposit>first.pickup and first.stock>first.deposit)
	retain("04-warehouse-settled")
	var summary := {"checks":checks,"first":first,"frames":states.size(),"timeline":states,
		"raster":[root.size.x,root.size.y],"preset":field.graphics.preset_name()}
	var f := FileAccess.open(OS.get_environment("T08_OUTPUT").path_join("playback.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(summary,"\t"))
	f.close()
	print("T08_REPLAY ",JSON.stringify({"checks":checks,"first":first,"ending_stock":field.inventory.stored,"position":pt(field.actor.global_position)}))
	await Session.drain_field_audio(self,field)
	field.queue_free()
	for i in 4: await process_frame
	quit(int(checks.values().has(false)))
