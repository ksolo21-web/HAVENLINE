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

const Prefs = preload("res://settings/field_settings.gd")
func exercise(mode:String) -> void:
	var cap := Engine.max_fps
	var original := Vector2(16,18)
	check(Prefs.movement(original)==original/82.0 and Prefs.strength(1.)==1.,"defaults")
	world.access.appearance = mode
	dock.toggle("Accessibility")
	await snap(mode+"-access")
	dock.choose("sound_settings")
	var panel = dock.get_child(-1)
	await snap(mode+"-sound")
	check(panel.colors==dock.Aurora.palette(mode),"theme")
	var cfg := ConfigFile.new()
	for index in 3:
		var key:String = ["music","ambience","sfx"][index]
		var bar = panel.body.find_child(key,true,false)
		touch(bar)
		var bus := AudioServer.get_bus_index(["Field Music","Field Ambience","Field Effects"][index])
		bar.value = 0
		check(AudioServer.is_bus_mute(bus),key+" silence at zero")
		bar.value = 30+index
		var gain:float = linear_to_db(bar.value/100.)
		if index==0: gain += world.sound._duck_db
		check(not AudioServer.is_bus_mute(bus) and is_equal_approx(AudioServer.get_bus_volume_db(bus),gain),key+" live gain")
		cfg.load(world.sound.SETTINGS_PATH)
		check(is_equal_approx(cfg.get_value("field_audio",key),bar.value/100.),key)
	panel.mute()
	cfg.load(world.sound.SETTINGS_PATH)
	check(world.sound._muted and AudioServer.is_bus_mute(AudioServer.get_bus_index("Field Output")) and cfg.get_value("field_audio","muted"),"mute")
	panel.cycle("haptics")
	check(Prefs.strength(1.)<1.,"low")
	panel.cycle("haptics")
	check(Prefs.strength(.65)==0 and Prefs.strength(.32)==0,"silent ceremony")
	panel.cycle("fps")
	check(Engine.max_fps==60,"60")
	panel.cycle("fps")
	check(Engine.max_fps==30,"30")
	panel.cycle("stick")
	check(Prefs.movement(original).length()<original.length()/82.,"low stick")
	panel.cycle("stick")
	check(Prefs.movement(original).length()>original.length()/82.,"high stick")
	panel.cycle("contrast")
	panel.cycle("cues")
	panel.cycle("text")
	panel.cycle("text")
	await snap(mode+"-contrast")
	panel.scroll.scroll_vertical = 99999
	await snap(mode+"-options")
	var live := Prefs.values.duplicate()
	Prefs.values.clear()
	Prefs.read()
	check(live==Prefs.values,"device preferences persist")
	hud.set_threat(true,true)
	check(hud.threat_text.text=="Attack!" and "HP" in hud.health_cue.text,"shape-independent cues")
	hud.set_threat(false)
	check(Prefs.cues() and panel.colors.edge==panel.colors.ink,"contrast and cues")
	var ink:float = panel.colors.ink.srgb_to_linear().get_luminance()
	var paper:float = panel.colors.solid.srgb_to_linear().get_luminance()
	check((maxf(ink,paper)+.05)/(minf(ink,paper)+.05)>=4.5,"readable contrast")
	for button in panel.box.find_children("*","Button",true,false):
		touch(button)
		check(button.get_combined_minimum_size().x<=panel.box.size.x+1,"fit "+button.text)
	panel.ask(true)
	panel.reset()
	check(Engine.max_fps==cap and not world.sound._muted,"reset")
	panel.hide()
	await process_frame
	var bad := ConfigFile.new()
	bad.set_value("device","fps",-1)
	bad.save("user://bad-test.cfg")
	Prefs.read("user://bad-test.cfg")
	check(Prefs.values.fps=="Default","malformed")
