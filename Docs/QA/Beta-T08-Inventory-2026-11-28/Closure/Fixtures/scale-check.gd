extends "res://tests/qa_worker_jobs.gd"

var native_output := OS.get_environment("T08_RECORD")

func shot(label: String) -> Vector2i:
	await process_frame
	RenderingServer.force_draw(false,1./60.)
	var image := root.get_texture().get_image()
	image.save_jpg(native_output.path_join(label+".jpg"),.82)
	return image.get_size()

func touch(index: int, at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index=index
	event.position=at
	event.pressed=pressed
	root.push_input(event,true)

func pinch() -> void:
	var center:=Vector2(root.get_visible_rect().size)*Vector2(.48,.45)
	game.clear_touch()
	touch(6,center-Vector2(18,0),true)
	touch(7,center+Vector2(18,0),true)
	await physics_frame
	for i in 12:
		var gap:=18.+float(i+1)*5.
		for j in 2:
			var drag:=InputEventScreenDrag.new()
			drag.index=6+j
			drag.position=center+Vector2(gap*(-1. if j==0 else 1.),0)
			root.push_input(drag,true)
		await physics_frame
	touch(6,center-Vector2(78,0),false)
	touch(7,center+Vector2(78,0),false)
	for i in 7: await physics_frame

func run() -> void:
	assert(OS.get_environment("XDG_DATA_HOME").begins_with("/run/lock/havenline-beta-t08/"))
	var large := OS.get_environment("T08_4K")=="1"
	root.size=Vector2i(3840,2160) if large else Vector2i(480,820)
	game=load("res://field_opening.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	worker=game.survivor
	for i in 4: await physics_frame
	setup_camp()
	var book = game.inventory
	for kind: String in ["wood","stone","meat"]:
		for item in 5: book.collect("scale-fixture-"+kind+"-"+str(item),kind)
		book.carried[kind] -= 2
		book.settlement.worker_load[kind] += 2
	book.collect("scale-cooked","meat")
	book.carried.meat -= 1
	book.settlement.cooked += 1
	book.settlement.held_meal += 1
	game.actor.position = Vector3(3.2,0,-4.75)
	worker.actor.position = game.actor.position+Vector3(-1.2,0,-.3)
	var camera: Camera3D = game.camera
	worker.actor.rotation.y = game.actor.rotation.y + PI
	game._inventory_changed()
	game.carry.sync()
	worker._sync_pack()
	for i in 12: await physics_frame
	game.set_physics_process(false)
	game.set_process(false)
	var captured: Vector2i = await shot("normal-4k" if large else "normal-portrait")
	check(captured==root.size,"capture raster matches live 3D viewport")
	if large: check(captured==Vector2i(3840,2160),"native 3840 by 2160")
	await pinch()
	var zoom: float = game.get_zoom_ratio()
	var detail: Vector2i = await shot("pinched-4k" if large else "pinched-portrait")
	check(zoom>1.2 and detail==captured,"real two-pointer zoom preserves the raster")
	var data:= {"root":str(root.size),"screen":str(captured),"pinch":zoom,
		"preset":game.graphics.preset_name(),"render_scale":root.scaling_3d_scale,"errors":errors}
	print("T08_SCALE ",JSON.stringify(data))
	await Session.drain_field_audio(self,game)
	game.queue_free()
	for i in 3: await process_frame
	quit(int(not errors.is_empty()))
