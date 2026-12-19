extends "res://tests/qa_level_complete_sequence.gd"
class Display extends "res://field_hud_display.gd":
	func read(_window:Window) -> void: pass

var dock
var hud
var shots := DisplayServer.get_name()!="headless"
var peak := 0
var folder := ""
func snap(label:String) -> void:
	for _i in 3: await process_frame
	peak = maxi(peak,OS.get_static_memory_usage())
	if shots:
		RenderingServer.force_draw(false)
		root.get_texture().get_image().save_png(folder+"/"+label+".png")

func run() -> void:
	root.gui_embed_subwindows = true
	if shots:
		RenderingServer.render_loop_enabled = false
		folder = OS.get_environment("CAPTURE_DIR")
	else: Session.prepare_headless_fields(self)
	world = Scene.instantiate()
	root.add_child(world)
	if not shots: Session._prime_headless_models(world.get_instance_id())
	world.set_physics_process(false)
	world.carry.set_physics_process(false)
	world.persist_requested = false
	hud = world.opening_hud
	dock = hud.camp_dock
	hud.display_metrics = Display.new()
	var metrics = hud.display_metrics
	metrics.mobile = true
	print("Closed bytes ",OS.get_static_memory_usage()," peak ",OS.get_static_memory_peak_usage())
	var before:Dictionary = world.inventory.snapshot().duplicate(true)
	for spec in [[948,1048,342],[1080,2520,422],[1968,2184,368],[1080,2520,400]]:
		if shots and spec[0]!=948: continue
		root.size = Vector2i(spec[0],spec[1])
		metrics.safe = Rect2(0,0,spec[0],spec[1])
		metrics.density = float(spec[2])/160
		metrics.physical_density = metrics.density
		metrics.foldable = spec[2] in [422,368]
		await process_frame
		hud.reflow()
		for mode in ["Light","Dark"]:
			hud.apply_aurora(mode)
			await exercise(mode)
			await process_frame
	check(before==world.inventory.snapshot(),"no progress changes")
	print("Open sample bytes ",peak," peak ",OS.get_static_memory_peak_usage()," closed again ",OS.get_static_memory_usage())
	print("Checks ",passed," failures ",failed)
	await Session.drain_field_audio(self,world)
	world.queue_free()
	await process_frame
	quit(int(failed>0))

func touch(control:Control) -> void:
	var size := control.size*Vector2(root.size)/root.get_visible_rect().size
	check(minf(size.x,size.y)+0.01>=48*float(hud.display_metrics.physical_density),"48 dp "+str(control.name)+" "+str(size))

func exercise(mode:String) -> void:
	var rows:Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/field_guide/w1_field_guide.json")).entries
	var book = preload("res://mission_book.gd").new({},"local",2)
	var keys:Array = JSON.parse_string(FileAccess.get_file_as_string("res://levels/data/camp_pressure.json")).enemy_types.keys()
	keys.append_array(book.catalog.guide_stations)
	keys.append_array(world.Inventory.PAYMENT_KINDS)
	keys.erase("fuel")
	for entry in rows:
		check(entry.key in keys and (not entry.model or ResourceLoader.exists(entry.model)),entry.key)
		keys.erase(entry.key)
		book.discover(entry.key)
		book.discover(entry.key)
	check(keys.is_empty() and book.count("field_guide")==rows.size(),"one discovery per key")
	dock.choose("Missions")
	var panel = dock.get_child(-1)
	panel.show_page(3)
	panel.body.get_child(0).pressed.emit()
	check(panel.page==8 and panel.colors==dock.Aurora.palette(mode),"guide navigation "+mode)
	await process_frame
	check(panel.layer.get_node("FieldGuide").find_children("*","Button",true,false)[5].disabled,"locked")
	var copy = world.Inventory.new()
	copy.configure(world.inventory.configured_costs)
	var sample := preload("res://mission_book.gd").new(copy.world_state,"local",10)
	for id in ["wolf","alpha_wolf","wood","meat","quarry_drill","watchtower"]: sample.discover(id)
	var saved:Dictionary = sample.state
	var cold = world.Inventory.new()
	cold.configure(world.inventory.configured_costs)
	check(cold.restore(JSON.parse_string(JSON.stringify(copy.snapshot()))) and cold.world_state.missions.local.discoveries==saved.discoveries,"cold discoveries")
	var original := JSON.stringify(saved)
	panel.inventory = copy
	for i in 3:
		panel.show_page(8+i)
		await snap(mode+str(i))
		for b in panel.layer.get_node("FieldGuide").find_children("*","Button",true,false): touch(b)
	panel.show_page(11)
	await snap(mode+"-detail")
	var specimen = panel.layer.find_child("GuideSpecimen",true,false)
	check(is_instance_valid(specimen),"specimen")
	if specimen:
		var view = specimen.get_viewport()
		var lens = view.get_camera_3d()
		check(view.own_world_3d and lens != world.camera,"isolated guide camera")
		var frame := Rect2(Vector2.ZERO, Vector2(view.size))
		for mesh in specimen.find_children("*","MeshInstance3D",true,false):
			if not mesh.mesh or not mesh.is_visible_in_tree(): continue
			for i in 8:
				var point: Vector3 = mesh.global_transform * mesh.get_aabb().get_endpoint(i)
				check(frame.has_point(lens.unproject_position(point)),"guide specimen fits")
	panel.hide()
	await process_frame
	await process_frame
	check(not is_instance_valid(specimen) and JSON.stringify(saved)==original,"released without awards")
