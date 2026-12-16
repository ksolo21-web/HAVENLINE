extends SceneTree
## Real HUD entry, touch, billing stub, pause and v18 field checkpoint.
const Session = preload("res://tests/lifecycle_test_profile.gd")
const Scene = preload("res://field_opening.tscn")
const Menu = preload("res://store/menu.gd")
var failures := []
var checks := 0

func _initialize() -> void:
	if not Session.isolated(self,get_script().resource_path): run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		push_error(message)

func tap(menu, title: String) -> void:
	for i in 4: await process_frame
	for button in menu.buttons:
		if button.text != title: continue
		var point: Vector2 = button.get_global_rect().get_center()
		for down in [true,false]:
			var touch := InputEventScreenTouch.new()
			touch.position = point
			touch.pressed = down
			root.push_input(touch,true)
		return
	check(false,"missing action "+title)

func run() -> void:
	var field = Scene.instantiate()
	root.add_child(field)
	Session._prime_headless_models(field.get_instance_id())
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	var dock = field.opening_hud.camp_dock
	dock.toggle("Pack")
	dock.choose("store")
	var menu = field.get_child(-1)
	check(menu is Menu and paused and not dock.sheet.visible,"HUD opens store and holds simulation")
	if menu is Menu:
		check(menu.shop.state.receipts.is_empty(),"empty new profile")
		await tap(menu,"Next")
		check(menu.section==1,"Gems section")
		await tap(menu,"$1.99   ·   Free")
		check(not menu.pending.is_empty() and menu.shop.state.gems==0,"confirm first")
		await tap(menu,"Confirm")
		check(menu.shop.state.gems==16 and not field.persist_blocked,"wallet saved")
		menu.go(2)
		await tap(menu,"Close")
		await process_frame
		check(not paused,"field resumes")
		var next = field.inventory.get_script().new()
		check(next.configure(field.inventory.configured_costs) and field.field_save.load_into(next)==OK and next.world_state.get(Menu.Service.KEY,{}).get("gems")==16,"reloaded receipt from field")
	await Session.drain_field_audio(self,field)
	field.queue_free()
	await process_frame
	print("STORE_FIELD ",checks-failures.size(),"/",checks," ",failures)
	quit(int(not failures.is_empty()))
