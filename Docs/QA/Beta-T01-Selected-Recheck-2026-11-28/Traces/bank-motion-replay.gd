extends "forest-route-support.gd"

const FRAME_COUNT := 180
const BANK_SOURCE := "grove@-8450,17190"
var stream_socket: StreamPeerTCP
var recorded := false
var timecodes: Array[float] = []
var phase_peaks := {}
var bank_row: Dictionary
var verify_only := OS.get_environment("T01_MOTION_DRY") == "1"

func _step() -> void:
	await super._step()
	if not recorded or timecodes.size() >= FRAME_COUNT:
		return
	await process_frame
	var bank = bank_row.get("live")
	var phase: String = bank.phase if is_instance_valid(bank) else "batched"
	phase_peaks[phase] = int(phase_peaks.get(phase, 0)) + 1
	if not verify_only:
		RenderingServer.force_draw(false, 1.0 / 60.0)
		var screenshot := root.get_texture().get_image()
		screenshot.convert(Image.FORMAT_RGB8)
		_check(stream_socket.put_data(screenshot.get_data()) == OK, "Send frame to the local encoder")
	timecodes.append(field.simulation_time)

func run() -> void:
	var dims := OS.get_environment("T01_SIZE").split("x")
	var raster := Vector2i(dims[0].to_int(),dims[1].to_int())
	root.size = raster
	forest_out = OS.get_environment("T01_OUT")
	field = load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	current_scene = field
	camera = field.camera
	origin = Vector2(root.get_visible_rect().size)*Vector2(.22,.77)
	await _coast(18)
	for route_point: Array in CASES.west:
		_check(await _walk(Vector3(route_point[0],0,route_point[1])),"Reach the west grove by touch")
	for row: Dictionary in field.forest.records:
		if row.id == BANK_SOURCE:
			bank_row = row
			break
	if bank_row.is_empty():
		printerr("Missing bank source in this fixture")
		quit(1)
		return
	var at: Vector3 = bank_row.transform.origin
	var direction := at.direction_to(field.actor.global_position)
	_check(await _walk(at+direction*3.95,.15,155),"Staging clearing remains reachable")
	await _coast(8)
	_check(field.is_source_available(BANK_SOURCE),"Bank pine begins standing")
	if not verify_only:
		_check(root.size == raster and root.scaling_3d_scale == 1.0,"Requested raster at Ultra render scale")
		stream_socket = StreamPeerTCP.new()
		_check(stream_socket.connect_to_host("127.0.0.1",OS.get_environment("T01_STREAM_PORT").to_int())==OK,
			"Connect to the local encoder")
		for i in 60:
			stream_socket.poll()
			if stream_socket.get_status()==StreamPeerTCP.STATUS_CONNECTED:
				break
			await process_frame
		if stream_socket.get_status()!=StreamPeerTCP.STATUS_CONNECTED:
			printerr("Local encoder could not be reached")
			quit(1)
			return
	recorded = true
	_check(await _walk(at+direction*2.52,.14,155),"Approach the bank pine using normal touch")
	while timecodes.size()<FRAME_COUNT:
		await _step()
	recorded = false
	if stream_socket:
		stream_socket.disconnect_from_host()
	var longest_step := 0.
	var shortest_step := 1.
	for i in range(1,timecodes.size()):
		var step := timecodes[i]-timecodes[i-1]
		longest_step = maxf(step,longest_step)
		shortest_step = minf(step,shortest_step)
	_check(phase_peaks.has("falling"),"Complete motion includes an actual bank pine fall")
	_check(phase_peaks.has("credited") or phase_peaks.has("batched"),"Candidate pine reaches harvest completion")
	var scene: PackedScene = field.field_env.pine_scenes[bank_row.variant]
	_check(scene.resource_path.contains("bank_pine"),"The captured tree uses the revised bank asset")
	var outcome := {"frames":timecodes.size(),"width":root.size.x,"height":root.size.y,
		"scale":root.scaling_3d_scale,"first_tick":timecodes.front(),"last_tick":timecodes.back(),
		"minimum_step":shortest_step,"maximum_step":longest_step,"source":BANK_SOURCE,
		"asset":scene.resource_path,"asset_sha256":FileAccess.get_sha256(scene.resource_path),
		"phase_counts":phase_peaks,"failures":failures,"verify_only":verify_only}
	var receipt := FileAccess.open(forest_out.path_join("motion-frame-trace.json"),FileAccess.WRITE)
	receipt.store_string(JSON.stringify(outcome,"\t"))
	receipt.close()
	print("T01_MOTION ",JSON.stringify(outcome))
	await SessionProof.drain_field_audio(self,field)
	field.queue_free()
	for i in 8:
		await process_frame
	quit(int(not failures.is_empty()))
