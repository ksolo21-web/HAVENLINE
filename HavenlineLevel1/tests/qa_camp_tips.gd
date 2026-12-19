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
	if shots:
		# Render through startup before sampling the first card.
		for frame in 4:
			await process_frame
			RenderingServer.force_draw(false)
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
	world.access.appearance = mode
	var tips = dock.camp_tips
	tips.stop()
	tips.path = "user://qa-camp-tips-%d.cfg" % OS.get_process_id()
	check("arrival" in tips.events(),"field triggers")
	tips.change(true)
	for n in [1,2]: tips.observe(n,["arrival","warning"])
	check(tips.pending.is_empty(),"no early hints")
	dock.toggle("Accessibility")
	dock.choose("tips_open")
	check(tips.blocked() and dock.tab=="Camp tips","modal exclusion")
	dock.choose("tips_toggle")
	check(not tips.enabled,"dock disable")
	dock.choose("tips_reset")
	for down in [true,false]:
		var outside := InputEventScreenTouch.new()
		outside.pressed = down
		outside.position = Vector2.ONE
		check(dock.handle(outside),"dismiss tips settings without moving")
	check(tips.enabled and not tips.blocked(),"dock replay")
	tips.observe(3,["pet_ready","discovery"])
	check(tips.pending.has("guide") and tips.pending.has("pets"),"discovery and first companion guidance")
	tips.change(true)
	tips.observe(3,["attack","damage"])
	check(tips.next_tip("attack").is_empty() and tips.next_tip("quiet").id=="repair","defer raid")
	for row in tips.catalog:
		tips.pending.clear()
		tips.observe(row.start,[row.trigger])
		check(row.id in tips.pending,"trigger "+row.id)
		if row.id in ["tower","meal","warning","storehouse"]:
			tips.present(row,"quiet")
			await snap(mode+"-"+row.id)
			check(is_instance_valid(tips.card),"card "+row.id)
			if tips.card:
				touch(tips.card)
				check(tips.position_card() and tips.card.get_theme_color("font_color")==dock.colors.ink,"safe and themed")
				var active = tips.card
				tips.present(tips.catalog.back(),"quiet")
				check(tips.card==active,"one active card")
				dock.toggle("Pack")
				check(not tips.card,"opening a modal hides the card")
				dock.dismiss(false)
				tips.reload()
				tips.present(row,"quiet")
				check(not tips.card,"once")
	tips.change(true)
	var previous_scale = hud.applied_font_scale
	hud.applied_font_scale = 1.3
	tips.present(tips.catalog.front(),"quiet")
	check(tips.card != null and tips.card.get_theme_font_size("font_size") >= 26,"scaled hint")
	if tips.card:
		var point: Vector2 = tips.card.get_global_rect().get_center()
		for down in [true,false]:
			var event := InputEventScreenTouch.new()
			event.pressed = down
			event.index = 2
			event.position = point
			check(dock.handle(event),"tip consumes its own gesture")
		check(tips.card == null and world.touch_id == -1,"dismiss did not start movement")
	hud.applied_font_scale = previous_scale
	tips.change(false)
	tips.observe(4,["arrival"])
	check(not tips.enabled and tips.pending.is_empty(),"off")
	tips.change(true)
	check(tips.seen.is_empty() and tips.enabled,"replay")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tips.path))
