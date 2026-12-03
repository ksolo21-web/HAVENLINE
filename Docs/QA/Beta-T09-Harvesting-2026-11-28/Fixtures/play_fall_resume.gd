extends "res://tests/field_route.gd"

const Scene = preload("res://field_opening.tscn")
const Session = preload("res://tests/lifecycle_test_profile.gd")
const DT := 1.0/60.
var movie := OS.get_environment("T08_PORT")!=""
var socket := StreamPeerTCP.new()
var film_tick := 0
var marks := {}
var results := {}

func check(label: String, passed: bool) -> void:
	results[label]=passed
	if not passed: push_error(label)

func frame_if_requested() -> void:
	if movie:
		await physics_frame
		await process_frame
		if film_tick%2==0:
			RenderingServer.force_draw(false,DT)
			var shot: Image=root.get_texture().get_image()
			shot.convert(Image.FORMAT_RGB8)
			if socket.put_data(shot.get_data())!=OK: check("complete engine raster",false)
	film_tick+=1

func open_world() -> void:
	field=Scene.instantiate()
	root.add_child(field)
	current_scene=field
	field.set_physics_process(false)
	camera=field.camera
	field.encounters.remaining=180.
	for wolf in field.enemies.duplicate(): field.encounters._remove(wolf)
	for i in 3: await process_frame

func run() -> void:
	assert(OS.get_environment("XDG_DATA_HOME").begins_with("/run/lock/havenline-beta-t08/"))
	if movie:
		root.size=Vector2i(640,400)
		root.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	await open_world()
	var tree: Node3D=field.resource_tree
	var id: String=tree.get_meta("field_source_id")
	field.actor.global_position=tree.global_position+Vector3.RIGHT*1.08
	camera.global_position=field.actor.global_position+field.camera_follow_offset
	if movie:
		check("encoder connected",socket.connect_to_host("127.0.0.1",int(OS.get_environment("T08_PORT")))==OK)
		while socket.get_status()==StreamPeerTCP.STATUS_CONNECTING:
			await process_frame
			socket.poll()
	for n in 250:
		field.simulation_time+=DT
		field._step_character(DT,0.)
		field.step_tree(DT)
		if tree.strikes>=2: await frame_if_requested()
		if tree.phase=="falling": break
	check("the collision sweep makes all three accepted cuts",tree.phase=="falling" and tree.strikes==3)
	field.actor.global_position=tree.global_position+Vector3.RIGHT*1.34
	camera.global_position=field.actor.global_position+field.camera_follow_offset
	for n in 17:
		field.step_tree(DT)
		await frame_if_requested()
	var agreed: float=tree.falling_clock
	marks["background_cut"]=film_tick
	field.notification(NOTIFICATION_APPLICATION_PAUSED)
	await Session.drain_field_audio(self,field)
	field.queue_free()
	await process_frame
	await open_world()
	tree=field.resource_tree
	check("same donor resumes the same committed fall",tree.phase=="falling" and tree.strikes==3 and is_equal_approx(tree.falling_clock,agreed))
	for n in 80:
		field.step_tree(DT)
		field._step_drops(DT)
		field.carry.advance(DT)
		await frame_if_requested()
		if not field.is_source_available(id) and n>43: break
	check("resumed donor credits exactly three physical bundles",field.drops.size()+int(field.inventory.carried.wood)==3 and not field.is_source_available(id))
	marks["regrowth_cut"]=film_tick
	for n in 300:
		field.lifecycle.advance(DT)
		if n>=260: await frame_if_requested()
	check("the same donor returned live after exactly 300 simulation ticks",field.is_source_available(id) and tree.phase=="rooted" and tree.strikes==0)
	check("no camera swap after restored scene",root.get_camera_3d()==camera)
	if movie: socket.disconnect_from_host()
	print("TRANSFER_CLOSURE ",JSON.stringify({"checks":results,"cuts":marks,"ticks":film_tick,"saved_fall":agreed}))
	await Session.drain_field_audio(self,field)
	field.queue_free()
	for i in 4: await process_frame
	quit(int(results.values().has(false)))
