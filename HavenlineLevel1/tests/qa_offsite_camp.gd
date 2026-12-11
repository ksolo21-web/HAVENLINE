extends "res://tests/qa_worker_jobs.gd"

const HERE := "res://tests/qa_offsite_camp.gd"
const FIELD_POINT := Vector3(32.,0.,26.)
const STEP := 1.0/60.0

func stock(kind: String, count: int, tag: String) -> void:
	for i in count:
		game.inventory.collect("offsite-%s-%s-%d" % [tag,kind,i],kind)
		game.inventory.deposit(kind)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var campaign := "--offsite-build" in args
	if not campaign and "--offsite-work" not in args:
		var result := 0
		for stage in ["--offsite-work", "--offsite-build"]:
			var private_dir := Session.make_directory()
			var code := Session.child(HERE,private_dir,stage)
			Session.remove_owned(private_dir)
			if code!=0: result = code
		quit(result)
		return
	var profile := Save.Profile.new()
	if not profile.configure(args):
		quit(2)
		return
	# #137 introduces two partially funded works orders and another paid crew
	# member by L7. Test the original unconnected workshops in an archived
	# owned camp, and the new meal-belt purchase from an independently earned L7.
	var installed := WorkshopProfile.install_earned_start(args,7) if campaign else WorkshopProfile.install_legacy_start(args,WORKER_CAMP)
	if not installed:
		push_error("Could not install the guarded offsite test profile")
		quit(2)
		return
	game = load("res://field_opening.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.set_process(false)
	for i in 3: await process_frame
	worker = game.survivor
	setup_camp()
	if campaign:
		check_offsite_purchase()
	else:
		check_offsite_workshops()
	var book = game.inventory
	var journal: Dictionary = book.settlement
	var raid = game.encounters.raids.clock
	var copy = game.Inventory.new()
	check(not game.persist_blocked and copy.configure(book.configured_costs) and copy.restore(book.snapshot()),"worker, stock, sales, repairs and plots conserve the saved balance")
	print("OFFSITE_CAMP ",JSON.stringify({
		"campaign":campaign,"checks":checks,"failures":errors,"elapsed":timelapsed,"worker_phase":worker.phase,
		"house_cash":journal.house_cash,"sales":journal.served,"product_stock":journal.product_store,
		"workshop_output":[journal.processed_wood,journal.processed_stone],"hoppers":journal.hoppers,"repair_spend":raid.spend,
		"build_order":book.build_order,"player_position":str(game.actor.position),"save_error":game.persist_error}))
	await Session.drain_field_audio(self,game)
	game.queue_free()
	await process_frame
	quit(0 if errors.is_empty() else 1)

func check_offsite_workshops() -> void:
	var book = game.inventory
	var journal: Dictionary = book.settlement
	var raid = game.encounters.raids.clock
	var line_id: String = game.Progress.FOOD_LINE
	var stock_before: Dictionary = journal.product_store.duplicate()
	var sales_before: int = journal.served
	var cash_before: int = journal.house_cash
	var pocket_before: int = journal.pocket_cash
	for kind in ["wood","stone","meat"]:
		stock(kind,18,"manual")
	book.collect("offsite-player-sentinel","metal")
	var pack_before: Dictionary = book.carried.duplicate()
	var repair_gate: String = game.gates[0].gate_id
	check(game.gates[0].active, "the resource gate is present before damage")
	raid.condition[repair_gate] = raid.hp(repair_gate) - 6
	var bill: Dictionary = raid.repair_bill(repair_gate)
	var spend_before: Dictionary = raid.spend.duplicate()
	game.actor.position = FIELD_POINT
	game.previous_dry_position = FIELD_POINT
	game._inventory_changed()
	check(game.encounters.raids._camp_unattended(),"player actually outside the raid's unattended radius")
	check(not worker._plot_authorized(line_id),"conveyor starts unselected")
	var seen := {}
	var supplied := {"wood": false, "stone": false}
	var hopper_before: Dictionary = journal.hoppers.duplicate()
	var repaired_once := false
	for i in 60*220:
		tick(STEP)
		seen[worker.phase] = true
		for kind: String in supplied:
			if journal.hoppers[kind]>hopper_before[kind]: supplied[kind] = true
			hopper_before[kind] = journal.hoppers[kind]
		if raid.repair_bill(repair_gate).is_empty() and raid.spend.get("wood",0)-spend_before.get("wood",0)==bill.get("wood",0) and raid.spend.get("stone",0)-spend_before.get("stone",0)==bill.get("stone",0):
			repaired_once = true
		if game.persist_blocked or (repaired_once and supplied.wood and supplied.stone and "collect_output" in seen and journal.house_cash>cash_before and journal.product_store.planks>stock_before.planks and journal.product_store.blocks>stock_before.blocks):
			break
	check(not game.persist_blocked,"offsite transactions remained save-valid")
	check("repair_site" in seen and repaired_once,"survivor repaired the paid gate with one exact bill")
	check(supplied.wood and supplied.stone and "supply_out" in seen and not book.complete(game.Progress.SUPPLY_LINE) and "collect_output" in seen and journal.product_store.planks>stock_before.planks and journal.product_store.blocks>stock_before.blocks,"survivor fed and cleared both unconnected workshops")
	check(journal.served>sales_before and journal.house_cash>cash_before and journal.pocket_cash==pocket_before,"survivor stocked counter and banked customer cash through real receipts")
	check(not book.complete(line_id) and book.paid[line_id].values().all(func(amount):return amount==0),"unselected conveyor spent nothing")
	check(game.actor.position.is_equal_approx(FIELD_POINT) and book.carried==pack_before,"player stayed away and their backpack remained intact")

func check_offsite_purchase() -> void:
	var book = game.inventory
	var line_id: String = game.Progress.FOOD_LINE
	game.actor.position = FIELD_POINT
	game.previous_dry_position = FIELD_POINT
	for kind in ["wood", "stone", "meat"]:
		stock(kind,18,"mixed-works")
	# A campaign pad can ask for processed goods the raw porter cannot carry.
	# Its raw deposit still has to land without indexing a nonexistent load slot.
	var plot := "L7_project_1"
	var paid_before: Dictionary = book.paid[plot].duplicate()
	for i in 60*150:
		tick(STEP)
		if book.paid[plot].wood>paid_before.wood or game.persist_blocked: break
	check(not game.persist_blocked and book.paid[plot].wood>paid_before.wood and book.paid[plot].planks==paid_before.planks and book.paid[plot].blocks==paid_before.blocks,"worker funded the mixed campaign pad from actual raw stock")
	check(not book.complete(line_id) and book.paid[line_id].values().all(func(amount):return amount==0),"unselected conveyor spent nothing")
	check(not book.offer_open(line_id), "Partial first works payments leave the meal tender closed")
	check(WorkshopProfile.complete_l7_first_works(book), "First works has balanced construction receipts")
	game._finish_purchase(plot)
	check(book.offer_open(line_id) and game.field_env.camp_layout_level == 6, "The first works receipt opens the tender before the fence")
	stock("wood",12,"chosen-line")
	stock("stone",8,"chosen-line")
	game.opening_hud.camp_dock.choose(line_id)
	# Let the worker reach the store and take a reservation for the offer.
	for i in 60*160:
		tick(STEP)
		if worker.assisted_plot==line_id or game.persist_blocked: break
	check(worker.assisted_plot==line_id,"survivor undertook the selected conveyor project")
	if worker.assisted_plot==line_id:
		game.settlement_loop.conveyors.menu.select(line_id)
		tick(STEP)
		check(worker.assisted_plot.is_empty() and not book.complete(line_id) and book.paid[line_id].values().all(func(amount):return amount==0),"revoking permission stops tender before any debit")
		game.settlement_loop.conveyors.menu.select(line_id)
	for i in 60*180:
		tick(STEP)
		if book.complete(line_id) or game.persist_blocked: break
	check(book.complete(line_id) and book.build_order.count(line_id)==1,"selected conveyor built by survivor once without the player returning")
