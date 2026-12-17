extends "res://tests/qa_level_complete_sequence.gd"

const Inventory = preload("res://field_inventory.gd")
const Objective = preload("res://mission_objective.gd")

func check_bills() -> void:
	var inv := Inventory.new()
	check(inv.configure(Objective.Settlement.Levels.campaign_offers()),"campaign costs")
	var fixture = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/w1_l03_start_v18.json"))
	check(inv.restore(fixture),"L3 restored")
	var first := Objective.current(inv)
	check(first.id == "L3_project_1" and not first.last,"start at first Stock Ring work")
	for kind in first.bill:
		inv.carried[kind] = first.bill[kind]
		check(inv.payment(first.id,kind,false,first.bill[kind]),"pay " + kind)
	var next := Objective.current(inv)
	check(next.id == "L3_project_2" and next.last,"last work is Firewood ring")
	inv.carried.wood = 1
	check(inv.payment(next.id,"wood",false),"partial payment")
	var updated := Objective.current(inv)
	check(updated.bill.wood == next.bill.wood-1 and updated.bill == inv.remaining(next.id),"actual remaining bill")
	var ledger := inv.mission_book()
	check(Objective.segments(Objective.Book.catalog.sets["3"],inv,ledger) == 2,"starting progress plus first receipt")

func press(panel, title: String) -> void:
	for button in panel.layer.find_children("*","Button",true,false):
		if button.text == title:
			button.pressed.emit()
			return
	check(false,"Missing button " + title)

func run() -> void:
	check_bills()
	Session.prepare_headless_fields(self)
	root.gui_embed_subwindows = true
	world = Scene.instantiate()
	root.add_child(world)
	Session._prime_headless_models(world.get_instance_id())
	world.set_physics_process(false)
	world.carry.set_physics_process(false)
	world.persist_requested = false
	var camera := root.get_camera_3d()
	var dock = world.opening_hud.camp_dock
	var before: Dictionary = world.inventory.snapshot().duplicate(true)
	dock.toggle("Pack")
	var original: Dictionary = dock.colors
	for palette in [dock.Aurora.LIGHT, dock.Aurora.DARK]:
		dock.colors = palette
		dock.choose("Missions")
		var screen = dock.get_child(-1)
		await process_frame
		check(screen.colors == palette and screen.get_theme_stylebox("panel").bg_color == palette.solid, "Missions follows dock appearance")
		screen.hide()
		await process_frame
	dock.colors = original
	dock.choose("Missions")
	var panel = dock.get_child(-1)
	await process_frame
	check(panel.selected == 1 and panel.page == 0,"opens current Chronicle")
	check(panel.objective.id == "center_hearth","first camp objective")
	press(panel,"3")
	press(panel,"Preview cache")
	check(panel.page == panel.CACHE and panel.preview.dog.visible,"dog preview")
	press(panel,"Chronicle")
	press(panel,"7")
	press(panel,"Preview cache")
	check(panel.preview.owl.visible and not panel.preview.dog.visible,"owl preview replaces dog")
	press(panel,"Chronicle")
	press(panel,"10")
	press(panel,"Preview chest")
	check(panel.preview.chest.visible and not panel.preview.owl.visible,"chapter chest")
	press(panel,"More")
	for tab in range(1,5):
		panel.show_page(tab)
		check(panel.body.get_child_count()>0,"journal page " + str(tab))
	press(panel,"Chronicle")
	press(panel,"Camp")
	await process_frame
	check(panel.selected == 1 and panel.page == panel.CAMP,"camp always targets current level")
	check(root.get_camera_3d() == camera and panel.preview.world_3d != world.get_world_3d(),"isolated presentation camera")
	check(world.inventory.snapshot() == before,"previews leave progress intact")
	press(panel,"Guide me")
	await process_frame
	check(dock.tracking == "center_hearth","guide connects to real field tracking")
	check(not is_instance_valid(panel) and root.get_camera_3d() == camera,"camera and preview teardown")
	await Session.drain_field_audio(self, world)
	world.queue_free()
	await process_frame
	print("mission panel checks ",passed," failed ",failed)
	quit(1 if failed else 0)
