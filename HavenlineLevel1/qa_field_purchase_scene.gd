extends SceneTree

const Scene = preload("res://field_opening.tscn")
const Rules = preload("res://field_progression.gd")
## #137 moves the tower and drill to Level 2. Keep the native cold read on L1.
const CAMPAIGN_ORDER := [Rules.HEARTH,Rules.FIRST,"storage_wood","storage_stone","storage_meat",Rules.SECOND,Rules.AXES,"camp_cooker","saw_bench"]
const TEST_OWNER := "owner-qa-field-purchase-interruption"
const STAGE_CONTENT := "Interrupted purchase candidate; never published."
var game
var checks := {}
var launched := 0
var clock := 0

func _initialize() -> void: call_deferred("run")

func check(id: String, value: bool) -> void:
	checks[id] = value
	if not value: push_error(id)

func approach(id: String, n: int, offset := Vector3.ZERO) -> void:
	stand(game.carry.receivers[id].global_position + offset,n)

func stand(at: Vector3, n: int) -> void:
	game.actor.global_position = at
	for i in n:
		game._step_receivers()
		if game.carry.flights.size()>0: launched+=1
		game.carry.advance(1./60.)
		clock+=1

func exercise_partial_restart() -> void:
	var is_read := "--house-partial-read" in OS.get_cmdline_user_args()
	if not is_read:
		for kind in ["wood","stone"]:
			var budget:int = game.inventory.costs[Rules.HEARTH].get(kind,0) + game.inventory.costs[Rules.FIRST].get(kind,0) + (game.inventory.costs.storage_wood.wood-1 if kind=="wood" else 0)
			for i in budget:
				game.inventory.collect("limited-%s-%s"%[kind,i],kind)
		game.carry.sync()
		approach(Rules.HEARTH,310)
		game.reveal_countdown=-1.
		game._apply_hearth(true,false)
		approach(Rules.FIRST,310)
		approach("storage_wood",120,Vector3(.55,0,0))
	check("Partial starter balance survives without free construction",game.inventory.paid.storage_wood.wood==game.inventory.costs.storage_wood.wood-1 and game.inventory.remaining("storage_wood").wood==1 and game.depot.house.tier==0 and game.depot.offer=="storage_wood")
	var lock_path: String = game.field_save.directory.path_join(game.FieldSave.LOCK)
	var stage_path := lock_path.path_join("inventory.stage")
	var primary: String = game.field_save.directory.path_join(game.FieldSave.PRIMARY)
	if not is_read:
		check("Last timber earned before interrupted purchase",game.inventory.collect("last-starter-timber","wood"))
		game._persist_world()
		var published := FileAccess.get_file_as_bytes(primary)
		var snapshot: Dictionary = game.inventory.snapshot().duplicate(true)
		var acquired := DirAccess.make_dir_absolute(lock_path) == OK
		check("Partial writer owns its test obstruction",acquired)
		if acquired:
			var marker_path := lock_path.path_join(TEST_OWNER)
			var marker := FileAccess.open(marker_path, FileAccess.WRITE)
			marker.close()
			var stage := FileAccess.open(stage_path, FileAccess.WRITE)
			var witness := STAGE_CONTENT + FileAccess.get_sha256(primary)
			stage.store_string(witness)
			stage.close()
			stand(Vector3.ZERO,2)
			approach("storage_wood",120,Vector3(.55,0,0))
			var rolled_back: Dictionary = game.inventory.snapshot()
			check("Interrupted real purchase pauses and rolls back every balance and receipt",game.persist_blocked and ["carried","stored","paid","collected","build_order"].all(func(key): return rolled_back[key] == snapshot[key]))
			check("Interrupted purchase keeps the primary, unpublished stage and unbuilt storehouse",not published.is_empty() and FileAccess.get_file_as_bytes(primary)==published and FileAccess.get_file_as_string(stage_path)==witness and game.depot.house.tier==0)
	if is_read:
		var locked := DirAccess.open(lock_path)
		var our_stage := FileAccess.file_exists(stage_path) and FileAccess.get_file_as_string(stage_path)==STAGE_CONTENT + FileAccess.get_sha256(primary)
		check("Restart ignores interrupted stage and restores earned timber exactly once",our_stage and not game.persist_blocked and game.inventory.carried.wood==1 and not game.inventory.collect("last-starter-timber","wood"))
		if our_stage and locked and locked.file_exists(TEST_OWNER) and locked.get_files().size()==2:
			check("Reader releases the fixture-owned purchase obstruction",locked.remove(TEST_OWNER)==OK and locked.remove("inventory.stage")==OK and DirAccess.remove_absolute(lock_path)==OK)
		check("Reopening on apron waits for new visit",game.depot.visit=="done")
		approach("storage_wood",120,Vector3(.55,0,0))
		check("Reload cannot spend without departure",game.inventory.paid.storage_wood.wood==game.inventory.costs.storage_wood.wood-1)
		game.actor.position=Vector3.ZERO
		game._step_receivers()
		approach("storage_wood",120,Vector3(.55,0,0))
		check("Existing partial consumed exactly once after re-entry",game.depot.house.tier==1 and game.inventory.paid.storage_wood.wood==game.inventory.costs.storage_wood.wood and game.inventory.carried.wood==0 and game.depot.offer=="storage_stone")
		check("Normal purchase exits with no stage or lock",not DirAccess.dir_exists_absolute(lock_path))
	print(JSON.stringify({"partial_restart":checks}))
	await preload("res://tests/lifecycle_test_profile.gd").drain_field_audio(self,game)
	game.queue_free()
	for i in 4: await process_frame
	quit(1 if checks.values().has(false) else 0)

func check_loose_wood() -> void:
	var origin := Vector3(-14.0, 0.0, 3.0)
	var tokens: Array = game._make_drops("wood", origin, 2, false)
	var wood_before: int = game.inventory.carried.wood
	game.actor.position = origin + Vector3.RIGHT * (game.PICKUP_RADIUS + 2.0)
	for tick in 25:
		game._step_drops(1./60.)
	var landed := tokens.size() == 2 and tokens.all(func(token): return game.drops.has(token) and game.drops[token].mesh.is_visible_in_tree() and game.drops[token].mesh.position.is_equal_approx(game.drops[token].at))
	check("Outside reach both landed wood bundles keep their real anchors and earn nothing",landed and game.inventory.carried.wood==wood_before)
	game.actor.position = origin
	for tick in 40:
		game._step_drops(1./60.)
		game.carry.advance(1./60.)
	check("Staying by two landed wood bundles earns each exactly once and clears its ground copy",tokens.size()==2 and tokens.all(func(token):return game.inventory.collected.get(token)=="wood" and not game.drops.has(token)) and game.inventory.carried.wood==wood_before+2)

func gate_named(id: String):
	for gate in game.gates:
		if gate.gate_id == id: return gate
	return null

func shut(gate) -> bool:
	return is_instance_valid(gate) and not gate.target_open and is_zero_approx(gate.angle)

func check_paid_gates() -> void:
	var south = gate_named("gate-south")
	var west = gate_named("gate-west-civilian")
	var east = gate_named("gate-east")
	var primary: String = game.field_save.directory.path_join(game.FieldSave.PRIMARY)
	var published := FileAccess.get_file_as_bytes(primary)
	check("One paid hearth is visible with its tender retired and both earned gates closed",game.inventory.build_order.count(Rules.HEARTH)==1 and game.camp_built.visible and not game.field_env.buy_anchor.visible and [south,west].all(func(gate): return shut(gate) and gate.active) and shut(east) and not east.active)
	if not is_instance_valid(south): return
	approach(Rules.HEARTH,90)
	check("Revisiting the retired hearth leaves the primary byte-for-byte unchanged",FileAccess.get_file_as_bytes(primary)==published and game.carry.flights.is_empty())
	game.actor.global_position = south.to_global(Vector3(0,0,1.3))
	for tick in 90: game.step_technical_gates(1./60.)
	check("Only the approached south gate opens without rewriting paid progress",south.target_open and south.angle>1.56 and shut(west) and shut(east) and not published.is_empty() and FileAccess.get_file_as_bytes(primary)==published)

func run() -> void:
	var partial_restart := "--house-partial-read" in OS.get_cmdline_user_args() or "--house-partial-write" in OS.get_cmdline_user_args()
	if partial_restart:
		var data_dir := OS.get_environment("XDG_DATA_HOME").simplify_path()
		if not data_dir.begins_with("/tmp/") or not OS.get_user_data_dir().begins_with(data_dir + "/"):
			printerr("The interrupted-purchase fixture requires an isolated temporary native data directory.")
			quit(2)
			return
	game=Scene.instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.carry.set_physics_process(false)
	if partial_restart:
		await exercise_partial_restart()
		return
	if "--native-resume-final" in OS.get_cmdline_user_args() or "--native-resume-legacy" in OS.get_cmdline_user_args():
		var legacy := "--native-resume-legacy" in OS.get_cmdline_user_args()
		var expected_order := [Rules.HEARTH,Rules.FIRST,"storage_meat","storage_stone","storage_wood",Rules.SECOND,Rules.TOWER,Rules.AXES] if legacy else CAMPAIGN_ORDER
		check("Independent native app slot reopened",game.field_save.native_profile and not game.persist_blocked)
		check("Purchased projects restored in their original order",game.inventory.build_order==expected_order)
		check("Existing paid upgrade restores three tools without another purchase",game.inventory.complete(Rules.AXES) and game.character_kit.count==3)
		check("Restored court has one advanced storehouse and all paid bays",game.field_env.perimeter_stage==3 and game.depot.house.tier==3 and game.depot.bins.values().all(func(a):return a.visible) and game.offer_floors.values().all(func(f):return f.visible==(f.shown_id not in Rules.LINES and f.shown_id not in Rules.ADDITIONAL_AXES and game.inventory.offer_open(f.shown_id))))
		check_paid_gates()
		print(JSON.stringify({"native_restart":checks}))
		game.sound.stop_playback()
		game.queue_free()
		for i in 4: await process_frame
		quit(1 if checks.values().has(false) else 0)
		return
	check("Actual game fresh save",not game.persist_blocked and game.inventory.build_order.is_empty())
	var floor := game.camp_built.get_node_or_null("AuthoredCampFloor") as MeshInstance3D
	check("Fresh court has physical snow and no paid camp floor",
		game.get_node("SnowGround_NoPaintedPaths") is StaticBody3D and not game.camp_built.visible
		and floor != null and not floor.is_visible_in_tree()
		and floor.find_children("*","CollisionObject3D",true,false).is_empty()
		and not game.camp_built.has_node("CampOnlySurface"))
	check_loose_wood()
	for kind in ["wood","stone","meat"]:
		var budget := 3
		for cost in game.inventory.costs.values(): budget+=int(cost.get(kind,0))
		for i in budget: game.inventory.collect(kind+str(i),kind)
	game.carry.sync()
	check("Only the central hearth payment is initially visible",game.field_env.buy_anchor.visible and game.offer_floors.values().all(func(f):return not f.is_visible_in_tree()))
	var hearth: Node3D = game.carry.receivers[Rules.HEARTH]
	var original: Dictionary = game.inventory.paid[Rules.HEARTH].duplicate()
	approach(Rules.HEARTH,90,Vector3(4,0,0))
	check("Stationary carrier outside the hearth cannot pay or reveal the camp",game.inventory.paid[Rules.HEARTH]==original and not game.camp_built.visible and game.carry.flights.is_empty())
	hearth.hide()
	approach(Rules.HEARTH,90)
	check("A hidden hearth cannot start tender even at its receiver",game.inventory.paid[Rules.HEARTH]==original and not game.camp_built.visible and game.carry.flights.is_empty())
	hearth.show()
	approach(Rules.HEARTH,310)
	check("Payment commits before hearth reveal",game.inventory.complete(Rules.HEARTH) and game.reveal_countdown>0.)
	game.reveal_countdown=-1.
	game._apply_hearth(true,true)
	check("Hearth reveals only first expansion and no storage",game.offer_floors[Rules.FIRST].is_visible_in_tree() and not game.depot.apron.is_visible_in_tree() and not game.depot.house.visible and not game.field_env.upgrade_anchor.is_visible_in_tree() and not game.offer_floors[Rules.AXES].is_visible_in_tree())
	approach(Rules.FIRST,310)
	check("Single starter offer after first expansion",game.depot.offer=="storage_wood" and game.depot.apron.visible and not game.depot.house.visible and not game.offer_floors[Rules.SECOND].is_visible_in_tree())
	for kind: String in ["wood","stone","meat"]:
		var id := "storage_"+kind
		game.actor.position=Vector3.ZERO
		game._step_receivers()
		approach(id,220,Vector3(.55,0,0))
		check(id+" purchased without chaining next tier",game.inventory.complete(id) and game.depot.bins[kind].visible and game.depot.visit=="done")
		check(id+" keeps only the authored apron visible",game.depot.apron.get_children().all(func(part):return not part.visible))

		var order: Array = game.inventory.build_order.duplicate()
		var paid_stock: Dictionary = game.inventory.stored.duplicate()
		approach(id,160,Vector3(-.55,0,0))
		check(id+" crossing the apron still requires leaving",game.inventory.build_order==order and game.depot.visit=="done")
		game.actor.position=Vector3.ZERO
		game._step_receivers()
		game.inventory.collect("fresh-load-"+kind,kind)
		stand(game.depot.APRON + Vector3(-.55,0,0),420)
		check(id+" left-side re-entry deposits through the shared apron",game.inventory.stored[kind]>paid_stock[kind] and game.depot.visit=="load")
	# The historical east corner now sits within reach of the live exterior
	# expansion. Walk both legacy centres after that real offer has retired,
	# so this negative control cannot accidentally exercise the live pad.
	var retired_corners := [Vector3(5.5,0,-3.5), Vector3(-3.6,0,3.2)]
	check("Retired corners are not a shared stock intake even with the expansion live",
		retired_corners.all(func(at): return game.depot.target_at(at).is_empty()))
	check("Original corner pads cannot accept payments or stock",game.find_children("*StoragePlot","",true,false).is_empty() and game.carry.receivers.storage_wood==game.depot.apron and game.carry.receivers.storage_stone==game.depot.upgrade_mark and game.carry.receivers.storage_meat==game.depot.upgrade_mark)
	check("Second expansion is the next build",game.offer_floors[Rules.SECOND].is_visible_in_tree() and not game.offer_floors[Rules.TOWER].is_visible_in_tree())
	check("Storehouse tender never cascades into the new expansion",game.inventory.remaining(Rules.SECOND)==game.inventory.costs[Rules.SECOND])
	# Withdraw through the normal exchange at each visible shelf, then pay
	# at the expansion on a separate visit.
	var exchange = game.settlement_loop.exchange
	for kind: String in ["wood","stone","meat"]:
		game.actor.global_position = exchange.pickup_position(kind)
		check(kind + " withdrawn from the authored shelf for the remaining construction", exchange.withdraw(kind))
		exchange.advance(.5)
		game.carry.sync(true)
	approach(Rules.SECOND,370)
	check("Extra axes open before the Level 2 tower and drill",game.offer_floors[Rules.AXES].is_visible_in_tree() and not game.offer_floors[Rules.TOWER].is_visible_in_tree() and not game.inventory.offer_open("quarry_drill"))
	approach(Rules.AXES,190)
	check("Paid axes upgrade equips three tools",game.inventory.complete(Rules.AXES) and game.character_kit.count==3)
	for id: String in ["camp_cooker","saw_bench"]:
		approach(id,160)
	stand(Vector3.ZERO,60)
	check("Probe starts with no residual construction flights", game.carry.flights.is_empty())
	check("Retired corner probe carries real unspent wood", game.inventory.carried.wood > 0)
	var receipts_before: Dictionary=game.inventory.paid.duplicate(true)
	var stored_before: Dictionary=game.inventory.stored.duplicate()
	var carried_before: Dictionary=game.inventory.carried.duplicate()
	for empty_corner in retired_corners:
		stand(empty_corner,60)
	check("Visits to retired corner positions cause no debit or deposit",game.inventory.paid==receipts_before and game.inventory.stored==stored_before and game.inventory.carried==carried_before and game.carry.flights.is_empty())
	var paid_plots: Array = game.offer_floors.keys().filter(func(id): return game.inventory.complete(id))
	check("Paid construction retires and automation remains an optional purchase",game.inventory.build_order==CAMPAIGN_ORDER and paid_plots.all(func(id):return not game.offer_floors[id].visible) and Rules.LINES.all(func(id):return not game.inventory.complete(id)))
	check("Existing unit flights and authored purchase cues executed",launched>0 and game.events.any(func(e):return e.event=="spend_meat") and game.events.filter(func(e):return e.event=="purchase").size()==CAMPAIGN_ORDER.size())
	var loader=game.FieldSave.new()
	var restored=game.Inventory.new()
	restored.configure(game.inventory.configured_costs)
	var configured:bool=loader.configure(OS.get_cmdline_user_args())
	var read_error:int=loader.load_into(restored)
	var before:Dictionary=game.inventory.snapshot()
	var after:Dictionary=restored.snapshot()
	check("Disk contains this order, typed balances and lifecycle",configured and read_error==OK and before.build_order==after.build_order and before.carried==after.carried and before.stored==after.stored and before.paid==after.paid and before.collected==after.collected and restored.world_state.has("pack"))
	if read_error != OK: print("Save read failure: ",read_error, " ",game.persist_error)
	# The route advances its receipt clocks explicitly, so the last construction
	# can still be displaying when the ledger is complete. Wait for its reveal.
	for tick in 50: await physics_frame
	check_paid_gates()
	print(JSON.stringify({"scene_checks":checks,"route_physics_ticks":clock}))
	await preload("res://tests/lifecycle_test_profile.gd").drain_field_audio(self,game)
	game.queue_free()
	for i in 4: await process_frame
	quit(1 if checks.values().has(false) else 0)
