extends "res://tests/qa_worker_jobs.gd"

var recording_socket := StreamPeerTCP.new()
var native := OS.get_environment("T08_PORT")!=""
var clips := {}
var film_frame := 0

func record_witness(focus: Vector3) -> void:
	var camera: Camera3D=game.camera
	camera.global_position=focus+game.camera_follow_offset
	camera.force_update_transform()
	await physics_frame
	await process_frame
	if film_frame%2==0:
		RenderingServer.force_draw(false,1./60.)
		var shot: Image=root.get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		if recording_socket.put_data(shot.get_data())!=OK: check(false,"video pixel frame reaches receiver")
	film_frame+=1

func run() -> void:
	assert(OS.get_environment("XDG_DATA_HOME").begins_with("/run/lock/havenline-beta-t08/"))
	if native:
		root.size=Vector2i(640,400)
		root.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	game=load("res://field_opening.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	for i in 4: await process_frame
	game.set_physics_process(false)
	game.set_process(false)
	worker=game.survivor
	setup_camp()
	game.actor.position=Vector3(-3.1,0.,-3.9)
	var retained_player: Vector3=game.actor.position
	if native:
		check(recording_socket.connect_to_host("127.0.0.1",int(OS.get_environment("T08_PORT")))==OK,"worker review encoder connects")
		while recording_socket.get_status()==StreamPeerTCP.STATUS_CONNECTING:
			await process_frame
			recording_socket.poll()
		check(recording_socket.get_status()==StreamPeerTCP.STATUS_CONNECTED,"worker review encoder is ready")
	for frame in 60*150:
		tick(1./60.)
		var phase: String=worker.phase
		if phase in ["chopping","mining"] and not clips.has(phase):
			var site: Node3D=worker.tree if phase=="chopping" else worker.assigned_bank
			clips[phase]={"source":site.get_meta("field_source_id"),"world_tick":frame,"output_frame":film_frame,"ticks":0}
		for kind: String in clips:
			if clips[kind].ticks>=99: continue
			clips[kind].ticks+=1
			var site: Node3D=worker.tree if kind=="chopping" else worker.assigned_bank
			var at: Vector3=worker.actor.global_position
			if is_instance_valid(site): at=at.lerp(site.global_position,.38)
			if native: await record_witness(at+Vector3.UP*.40)
		if clips.size()==2 and clips.values().all(func(row):return row.ticks>=99): break
	var axe: Array=game.events.filter(func(row):return row.event=="survivor_chop_contact")
	var pick: Array=game.events.filter(func(row):return row.event=="survivor_mine_contact")
	check(clips.size()==2 and not axe.is_empty() and not pick.is_empty(),"autonomous forester records actual axe and pick surface contacts")
	check(worker.actor.tool.scene_file_path==game.character_kit.AXE.resource_path
		and worker.actor.mining_tool.scene_file_path==game.character_kit.PICK.resource_path,"settled worker uses the authored axe and pickaxe")
	check(game.actor.position==retained_player and not game.persist_blocked,"player stays parked while unassisted worker acts")
	if native: recording_socket.disconnect_from_host()
	print("TRANSFER_CLOSURE ",JSON.stringify({"checks":checks.size(),"failures":errors,"clips":clips,"axe":[axe.size(),axe.front()],"pick":[pick.size(),pick.front()],"film_ticks":film_frame}))
	await Session.drain_field_audio(self,game)
	game.queue_free()
	for i in 4: await process_frame
	quit(int(not errors.is_empty()))
