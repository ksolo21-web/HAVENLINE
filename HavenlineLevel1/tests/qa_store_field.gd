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
		await tap(menu,menu.price_text(menu.shop.items.gem_pack_pocket))
		check(not menu.pending.is_empty() and menu.shop.state.gems==0,"confirm first")
		await tap(menu,"Confirm")
		check(menu.shop.state.gems==20 and not field.persist_blocked,"wallet saved")
		menu.shop.state.gems=0
		menu.reload_saved()
		check(menu.shop.state.gems==20 and menu.shop.state.receipts.size()==1,"restore reads one durable receipt")
		menu.go(2)
		await tap(menu,"Close")
		await process_frame
		check(not paused,"field resumes")
		var next = field.inventory.get_script().new()
		check(next.configure(field.inventory.configured_costs) and field.field_save.load_into(next)==OK and next.world_state.get(Menu.Service.KEY,{}).get("gems")==20,"reloaded receipt from field")
		# One receipt, one active companion across both UIs and a cold load.
		dock.toggle("Pack")
		dock.choose("store")
		menu = field.get_child(-1)
		menu.go(5)
		menu.review(menu.shop.quote("pet_dog","gems"))
		menu.buy()
		check(menu.shop.state.gems == 16 and field.pets.is_owned("pet_dog"),"one dog purchase reaches Pack")
		menu.wear("pet_dog")
		check(is_instance_valid(field.pets.dog) and field.pets.active_pet()=="pet_dog","wear in store spawns dog")
		menu.load_slot(0,true)
		menu.close()
		await process_frame
		dock.toggle("Pack")
		dock.choose("pets")
		check(dock.tab == "Pets" and dock.commands[0][1]=="pet_none","Pack shows store selection")
		dock.choose("pet_none")
		check(not field.pets.dog and not field.inventory.world_state.store_v1.equipped.has("pet"),"Pack unequips store pet")
		dock.dismiss(false)
		dock.toggle("Pack")
		dock.choose("store")
		menu = field.get_child(-1)
		menu.load_slot(0,false)
		check(is_instance_valid(field.pets.dog),"restored loadout spawns companion")
		menu.close()
		await process_frame
		check(field.field_save.load_into(next)==OK and field.Pets.new(next).active_pet()=="pet_dog" and next.world_state.store_v1.gems==16,"cold companion and wallet")
		field.pets.unequip()
		# Isolate the presentation from the construction ledger. Use the real
		# counter, visitor and market transaction, with one already-stocked meal.
		var counter = field.counter
		var journal: Dictionary = field.inventory.settlement
		counter.set_active(true,journal.served)
		counter._admit()
		var id := int(journal.served)+1
		var market = preload("res://field_market.gd")
		journal.market.order = market.new_order(id,1)
		var due := int(journal.market.order.price)
		var till := int(journal.market.counter_cash)
		counter.queue.front().body.position = counter.customer_point.position
		counter.take_payment = func(number): return counter.awaiting_payment(number) and market.sell(journal,number)
		check(not Menu.Jobs.deliver(counter),"cannot deliver unstocked meal")
		journal.counter_stock = 1
		check(Menu.Jobs.deliver(counter) and journal.counter_stock==0 and journal.market.counter_cash==till+due,"instant delivery still pays normal cash")
		check(not Menu.Jobs.deliver(counter) and journal.served==id,"no duplicate delivery")
	var save = field.field_save
	var costs = field.inventory.configured_costs
	await Session.drain_field_audio(self,field)
	field.queue_free()
	await process_frame
	# Simulate a fresh process with the existing L6 save, including its idle
	# wildlife. Verify disk evidence of both impression and player dismissal.
	var state = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/w1_l06_start_v18.json"))
	state.world.tutorial_finished = true
	check(preload("res://account/account_replica.gd").commit_to_save(save,costs,state),"seed earned L6")
	remove_meta("store_launch_checked")
	Menu.Service.opening_checked = false
	var game = Scene.instantiate()
	root.add_child(game)
	Session._prime_headless_models(game.get_instance_id())
	game.set_physics_process(false)
	game.carry.set_physics_process(false)
	check(not game.inventory.world_state.has(Menu.Service.KEY),"cold checkpoint unchanged on scene entry")
	await process_frame
	var promos = game.get_children().filter(func(c): return c is Menu and c.promo)
	check(promos.size()==1,"one offer on quiet L6 launch")
	if promos.size()==1:
		var disk = game.inventory.get_script().new()
		check(disk.configure(costs) and game.field_save.load_into(disk)==OK and disk.world_state[Menu.Service.KEY].promo_shown>0,"impression persisted")
		await tap(promos[0],"Dismiss")
		check(game.field_save.load_into(disk)==OK and disk.world_state[Menu.Service.KEY].promo_dismissed,"dismiss persisted")
	await Session.drain_field_audio(self,game)
	game.queue_free()
	await process_frame
	print("STORE_FIELD ",checks-failures.size(),"/",checks," ",failures)
	quit(int(not failures.is_empty()))
