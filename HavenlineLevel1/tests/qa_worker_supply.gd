extends SceneTree
## Fork an earned in-transit receipt into normal delivery and a blocked loading bay.
const Session = preload("res://tests/lifecycle_test_profile.gd")
const Save = preload("res://field_save.gd")
const WorkshopProfile = preload("res://tests/qa_workshop_profile.gd")
const SELF := "res://tests/qa_worker_supply.gd"
const WORKSHOP := ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2","camp_cooker","saw_bench","quarry_drill","watchtower","orbit_upgrade"]
var game
var failures: Array[String] = []
var checked := 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, label: String) -> void:
	checked += 1
	if not condition: failures.append(label)

func pickup() -> void:
	check(WORKSHOP.all(func(id): return game.inventory.complete(id)),"historical paid workstations are available")
	game._apply_hearth(true,false)
	for i in game.inventory.survivor_cost: game.inventory.collect("supply-rescue-%d"%i,"wood")
	game.inventory.carried.wood -= game.inventory.survivor_cost
	var journal: Dictionary = game.inventory.settlement
	journal.survivor_wood = game.inventory.survivor_cost
	journal.survivor_paid = true
	journal.rescued = true
	check(game.survivor._next_supply().is_empty(),"empty shelves cannot fund a worker dispatch")
	game.inventory.collect("extra-stone","stone")
	game.inventory.deposit("stone")
	game._inventory_changed()
	game.survivor.actor.position = game.survivor.READY
	game.survivor.phase = "waiting_storage"
	for i in 300:
		game.survivor.advance(1./60.)
		if game.survivor.phase == "supply_out": break
	check(journal.worker_supply=="stone" and game.inventory.stored.stone==0,"physical withdrawal debits one stone and persists cargo")
	check(game.depot.at_loading_area(game.survivor.actor.position) and game.survivor.actor.position.distance_to(game.survivor._shelf_apron())<.03,"survivor walked to the loading door")
	check(game.survivor.supply_model.get_child_count()>0,"worker carries the stone asset")
	# A stationary turn can precede the first stride. Observe the real cross-yard
	# transit before the carrier reaches the drill loading apron.
	var crossed := false
	var before_inlet := true
	for frame in 180:
		game.survivor.advance(1./60.)
		var feet:Vector3=game.survivor.actor.position
		before_inlet=before_inlet and journal.hoppers.stone==0 and journal.worker_supply=="stone"
		if feet.distance_to(game.survivor._shelf_apron())>=.7 and feet.distance_to(game.survivor._supply_apron("stone"))>.55:
			crossed=true
			break
	check(crossed and before_inlet and game.survivor.phase=="supply_out","ordinary porter physically crosses the yard with stone and no early hopper credit")
	game._persist_world()

func delivery(full: bool) -> void:
	var worker = game.survivor
	var journal: Dictionary = game.inventory.settlement
	check(journal.worker_supply=="stone" and worker.phase=="supply_out" and game.inventory.stored.stone==0,"cold load resumes one paid unit")
	if full:
		for i in 4:
			game.inventory.collect("full-hopper-%d"%i,"stone")
			game.inventory.carried.stone -= 1
			journal.hoppers.stone += 1
		game._inventory_changed()
	var lane_clear := true
	var reached_input := false
	var entered_bay := false
	for i in 1800:
		worker.advance(1./60.)
		var pos: Vector3 = worker.actor.position
		var house: Vector3 = pos-game.depot.SITE
		var in_house_wall := absf(house.x)<1.66 and absf(house.z)<1.25
		lane_clear = lane_clear and game.field_env.is_inside_camp(pos) and not in_house_wall
		if worker.phase == "supply_unload":
			reached_input = true
			entered_bay = game.processors.at_station(pos)=="stone" and pos.distance_to(worker._supply_apron("stone"))<.04
		if journal.worker_supply=="": break
	check(reached_input and entered_bay and lane_clear,"real survivor carried stone around the house to drill")
	check(journal.worker_supply=="","in-transit receipt clears once")
	var restored = game.Inventory.new()
	check(restored.configure(game.inventory.configured_costs) and restored.restore(game.inventory.snapshot()),"all material conserved after delivery")
	if full:
		check(game.depot.at_loading_area(worker.actor.position) and worker.actor.position.distance_to(worker._shelf_apron())<.04,"full hopper sends survivor back to the loading door")
		check(game.inventory.stored.stone==1 and journal.hoppers.stone==4,"full hopper returns exactly one stone to shelf")
	else:
		check(game.inventory.stored.stone==0 and journal.hoppers.stone==1,"completed trip feeds one stone without player input")
		for i in 92: game.settlement_loop.advance_unattended(1./60.)
		check(journal.hoppers.stone==0 and journal.processed_stone==1,"autonomous drill finishes delivered stone once")
	check(game.inventory.stored.wood==0 and game.inventory.stored.meat==0,"other shelf balances unchanged")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var mode := ""
	for name in ["pickup","deliver","full"]:
		if name in args: mode=name
	if mode.is_empty():
		var first := Session.make_directory()
		var second := Session.make_directory()
		var status := Session.child(SELF,first,"pickup")
		if status==0: status = DirAccess.copy_absolute(first.path_join(Save.PRIMARY),second.path_join(Save.PRIMARY))
		if status==0: status = Session.child(SELF,first,"deliver")
		if status==0: status = Session.child(SELF,second,"full")
		Session.remove_owned(first)
		Session.remove_owned(second)
		quit(status)
		return
	var guard = Save.Profile.new()
	if not guard.configure(args):
		quit(2)
		return
	# #137 locks new quarry and tower purchases until L2. An existing owner
	# isolates the unaided stone-portering and blocked-hopper receipt paths.
	if mode=="pickup" and not WorkshopProfile.install_legacy_start(args,WORKSHOP):
		quit(2)
		return
	game = load("res://field_opening.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.actor.position = Vector3(4,0,1)
	if mode=="pickup": pickup()
	else: delivery(mode=="full")
	print(JSON.stringify({"phase":mode,"checks":checked,"failures":failures}))
	game.sound.stop_playback()
	game.queue_free()
	for i in 4: await process_frame
	quit(0 if failures.is_empty() else 1)
