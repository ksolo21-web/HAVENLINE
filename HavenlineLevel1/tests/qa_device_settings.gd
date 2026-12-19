extends "res://tests/qa_level_complete_sequence.gd"
class Display extends "res://field_hud_display.gd":
	func read(_window:Window) -> void: pass

var dock
var hud
var shots := DisplayServer.get_name()!="headless"
var peak := 0
var folder := ""
var prefix := ""
func snap(label:String) -> void:
	for _i in 3: await process_frame
	peak = maxi(peak,OS.get_static_memory_usage())
	if shots:
		RenderingServer.force_draw(false)
		root.get_texture().get_image().save_png(folder+"/"+prefix+label+".png")

func run() -> void:
	root.gui_embed_subwindows = true
	if shots:
		RenderingServer.render_loop_enabled = false
		folder = OS.get_environment("CAPTURE_DIR")
	else: Session.prepare_headless_fields(self)
	# The runner supplies a disposable user directory. Protect existing
	# preferences when someone invokes the script directly, too.
	var original_files := {}
	for path in [Prefs.PATH, preload("res://field_audio.gd").SETTINGS_PATH]:
		if FileAccess.file_exists(path):
			original_files[path] = FileAccess.get_file_as_bytes(path)
		else:
			original_files[path] = null
	var defaults := ConfigFile.new()
	defaults.save(Prefs.PATH)
	var broken := ConfigFile.new()
	broken.set_value("field_audio", "music", "broken")
	broken.set_value("field_audio", "sfx", -0.5)
	broken.set_value("field_audio", "muted", "no")
	broken.save(preload("res://field_audio.gd").SETTINGS_PATH)
	world = Scene.instantiate()
	root.add_child(world)
	if not shots: Session._prime_headless_models(world.get_instance_id())
	world.set_physics_process(false)
	world.carry.set_physics_process(false)
	world.persist_requested = false
	check(not world.sound._muted and world.sound._levels.music == 1.0 and world.sound._levels.sfx == 1.0, "malformed audio fields default individually")
	hud = world.opening_hud
	dock = hud.camp_dock
	hud.display_metrics = Display.new()
	var metrics = hud.display_metrics
	metrics.mobile = true
	if shots:
		for frame in 10: await process_frame
		for frame in 4: RenderingServer.force_draw(false)
	print("Closed bytes ",OS.get_static_memory_usage()," peak ",OS.get_static_memory_peak_usage())
	var before:Dictionary = world.inventory.snapshot().duplicate(true)
	for spec in [[948,1048,342],[1080,2520,422],[1968,2184,368],[1080,2520,400]]:
		if shots and spec[0] not in [948, 1968]: continue
		root.size = Vector2i(spec[0],spec[1])
		prefix = str(spec[0])+"-"
		metrics.font_scale = 1.3 if spec[0] == 1968 else 1.0
		metrics.safe = Rect2(0,0,spec[0],spec[1])
		metrics.density = float(spec[2])/160
		metrics.physical_density = metrics.density
		metrics.foldable = spec[2] in [422,368]
		await process_frame
		hud._refresh_display()
		hud.reflow()
		for mode in ["Light","Dark"]:
			hud.apply_aurora(mode)
			await exercise(mode)
			await process_frame
	await check_muted_cues()
	check(before==world.inventory.snapshot(),"no progress changes")
	print("Open sample bytes ",peak," peak ",OS.get_static_memory_peak_usage()," closed again ",OS.get_static_memory_usage())
	print("Checks ",passed," failures ",failed)
	await Session.drain_field_audio(self,world)
	world.queue_free()
	await process_frame
	for path in original_files:
		if original_files[path] == null:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		else:
			var file := FileAccess.open(path, FileAccess.WRITE)
			file.store_buffer(original_files[path])
			file.close()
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
	check_field_labels()
	dock.choose("sound_settings")
	var panel = dock.get_child(-1)
	await snap(mode+"-sound")
	check(panel.colors==dock.Aurora.palette(mode),"theme")
	await touch_path(panel)
	var cfg := ConfigFile.new()
	for index in 3:
		var key:String = ["music","ambience","sfx"][index]
		var bar = panel.body.find_child(key,true,false)
		touch(bar)
		check(bar.get_global_rect().encloses(bar.get_node("Handle").get_global_rect()), key+" visible thumb")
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
	check_field_labels()
	panel.options.scroll_vertical = 99999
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
		check(button.get_combined_minimum_size().x <= button.size.x+1, "text fits "+button.text)
		check(not hud._fold_band().intersects(button.get_global_rect()), "no control under hinge "+button.text)
		check(button.get_combined_minimum_size().x<=panel.box.size.x+1,"fit "+button.text)
	check(panel.scroll != panel.options if root.size.x == 1968 else panel.scroll == panel.options, "split only at vertical fold")
	var pane: Rect2 = hud.hud_pane(hud.dock_pane(hud._safe_rect()), false).grow(-10)
	var nominal := minf(pane.size.x/21, panel.touch*0.36)
	var expected := roundi(nominal*maxf(hud.display_metrics.font_scale,1.2))
	check(panel.body.find_child("Mute all",true,false).get_theme_font_size("font_size") == expected, "larger of device and OS applied once")
	for column in panel.box.get_children():
		check(hud._safe_rect().encloses(column.get_global_rect()), "column inside safe area")
		check(not column.get_global_rect().intersects(hud._fold_band()), "column outside hinge")
	if not shots and root.size.x == 1968: await resize_open_panel(panel)
	panel.ask(true)
	await process_frame
	check(panel.gui_get_focus_owner().text == "Cancel", "safe confirmation focus")
	panel.ask(false)
	check(world.sound._muted and Prefs.cues(), "cancel reset leaves custom values")
	check(panel.gui_get_focus_owner() == panel.box.find_child("Reset to defaults", true, false), "cancel returns focus")
	panel.ask(true)
	panel.reset()
	check(Engine.max_fps==cap and not world.sound._muted,"reset")
	check(world.access.appearance == mode and panel.colors == dock.Aurora.palette(mode), "reset keeps appearance")
	await process_frame
	var close: Button = panel.box.find_child("Close",true,false)
	var point := close.get_global_rect().get_center()
	panel.push_input(finger_at(point, true), true)
	panel.push_input(finger_at(point, false), true)
	await process_frame
	check(not dock.sound_settings_open(), "native Close returns to play")
	check_stick()
	var bad := ConfigFile.new()
	bad.set_value("device","fps",-1)
	bad.save(Prefs.PATH)
	Prefs.read()
	check(Prefs.values.fps=="Default","malformed")

func finger_at(point: Vector2, down: bool, index := 6) -> InputEventScreenTouch:
	var tap := InputEventScreenTouch.new()
	tap.position = point
	tap.index = index
	tap.pressed = down
	return tap

func drag_to(point: Vector2) -> InputEventScreenDrag:
	var drag := InputEventScreenDrag.new()
	drag.position = point
	drag.index = 6
	return drag

func touch_path(panel) -> void:
	var bar: HSlider = panel.body.find_child("music", true, false)
	var track := bar.get_global_rect()
	var start := track.get_center()
	var before_write := FileAccess.get_file_as_bytes(world.sound.SETTINGS_PATH)
	check(bar.value == 100 and world.sound._levels.music == 1.0, "drag starts at full volume")
	check(panel.scroll.get_global_rect().has_point(start), "slider in view")
	panel.push_input(finger_at(start, true), true)
	panel.push_input(drag_to(start - Vector2(track.size.x * 0.25, 0)), true)
	check(bar.value == 25 and world.sound._levels.music == 0.25, "native drag previews gain")
	panel.push_input(finger_at(start, true, 7), true)
	panel.push_input(finger_at(start, false, 7), true)
	check(bar.value == 25, "second touch cannot steal slider")
	var cfg := ConfigFile.new()
	check(FileAccess.get_file_as_bytes(world.sound.SETTINGS_PATH) == before_write, "drag defers disk write")
	panel.push_input(finger_at(start - Vector2(track.size.x * 0.25, 0), false), true)
	cfg.load(world.sound.SETTINGS_PATH)
	check(cfg.get_value("field_audio","music",1.0) == 0.25, "release persists gain")
	var end := start - Vector2(0, panel.touch * 0.8)
	panel.push_input(finger_at(start, true), true)
	panel.push_input(drag_to(end), true)
	panel.push_input(finger_at(end, false), true)
	check(bar.value == 25, "vertical swipe leaves gain alone")
	if panel.body.size.y > panel.scroll.size.y + 1:
		check(panel.scroll.scroll_vertical > 0, "native vertical swipe scrolls the list")
	var button: Button = panel.body.find_child("Mute all", true, false)
	panel.scroll.ensure_control_visible(button)
	await process_frame
	var center := button.get_global_rect().get_center()
	panel.push_input(finger_at(center, true), true)
	var cancel := finger_at(center, false)
	cancel.canceled = true
	panel.push_input(cancel, true)
	check(not world.sound._muted, "cancelled tap does not mute")
	panel.push_input(finger_at(center, true), true)
	panel.push_input(finger_at(center, false), true)
	await process_frame
	check(world.sound._muted and panel.gui_get_focus_owner() == panel.body.find_child("Mute all",true,false), "touch toggles mute and preserves focus")
	check(world.touch_id == -1 and world.trial_camera.fingers.is_empty(), "popup isolates field gestures")
	if world.sound._muted: panel.mute()
	await process_frame

func check_stick() -> void:
	var start := root.get_visible_rect().get_center()
	var end := start + Vector2(20, 10)
	for setting in ["Low", "High", "Standard"]:
		Prefs.values.stick = setting
		world._input(finger_at(start, true))
		var drag := drag_to(end)
		world._input(drag)
		check(world.touch_id == 6 and world.touch_now.is_equal_approx(start + Prefs.stick_delta(end-start)), "field drag " + setting)
		check(world.trial_camera.fingers.get(6) == end and drag.position == end and Prefs.movement(Vector2(500, 0)) == Vector2.RIGHT, "raw gesture and speed cap " + setting)
		world._input(finger_at(end, false))
		check(world.touch_id == -1, "stick released")

func resize_open_panel(panel) -> void:
	var old_size := root.size
	var old_safe: Rect2 = hud.display_metrics.safe
	for extent in [Vector2i(2184,1968), old_size]:
		hud.display_metrics.safe = Rect2(Vector2.ZERO, Vector2(extent)) if extent != old_size else old_safe
		root.size = extent
		for frame in 5: await process_frame
		check(panel.visible and panel.size == Vector2i(hud.get_viewport_rect().size), "resizes while open")
		check(panel.box.get_child_count() == (2 if extent.x < extent.y else 1), "rotation updates pane count")
		for column in panel.box.get_children():
			check(not column.get_global_rect().intersects(hud._fold_band()), "rotation avoids hinge")
		check(world.sound._muted and Prefs.cues(), "rotation preserves controls")

func check_muted_cues() -> void:
	world.sound.set_muted(true)
	Prefs.values.cues = "On"
	hud.set_health(30, 30)
	hud.set_health(16, 30)
	hud.set_threat(true, true)
	check(hud.damage_text.visible and hud.damage_text.text == "Hit −14", "muted damage stays visible")
	check(hud.health_cue.visible and hud.health_cue.text in hud.health_cue.accessibility_name, "low health spoken text agrees")
	check(hud.threat_text.visible and hud.threat_text.accessibility_name == "Attack!", "muted attack warning")
	Prefs.values.cues = "Off"
	hud.refresh_health_cue()
	check("Low HP" not in hud.health_cue.accessibility_name and hud.health_cue.text in hud.health_cue.accessibility_name, "spoken health refreshed without a second hit")
	var sites = world.encounters.raids.sites
	sites.flash_status("Raid · South gate breached")
	sites.update_notice(0.0)
	var notice = sites.notice
	for i in 3: await process_frame
	check(notice.notice.is_visible_in_tree() and notice.notice.text == notice.notice.accessibility_name, "raid accessible while muted")
	check(notice.panel.size.x >= notice.notice.get_minimum_size().x, "raid caption fits")
	world.access.values.captions = true
	world._event("world_complete", world.actor.global_position, "victory")
	check(hud.event_caption.visible and hud.event_caption.text == "World 1 complete", "muted finale caption")
	world.sound.set_muted(false)

func check_field_labels() -> void:
	var card: Rect2 = world.world_map.mini.get_global_rect()
	var text: Rect2 = world.world_map.mini_label.get_global_rect()
	check(card.encloses(text), "Map caption inside card %s %s" % [text,card])
	check(not text.intersects(world.world_map.preview.get_global_rect()), "Map caption below preview")
	for name in dock.tabs:
		var tab: Button = dock.tabs[name]
		var group: HBoxContainer = tab.get_node("TabLabel")
		var bounds := tab.get_global_rect()
		var actual := group.get_global_rect()
		check(actual.position.x >= bounds.position.x and actual.end.x <= bounds.end.x, "%s contents inside tab %s %s" % [name, actual, bounds])
