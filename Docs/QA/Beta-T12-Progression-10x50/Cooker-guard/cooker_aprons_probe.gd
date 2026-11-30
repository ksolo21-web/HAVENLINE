extends SceneTree
const QA = preload("res://tests/lifecycle_test_profile.gd")
var game
var checks := {}
var mode := "output"

func _initialize() -> void: call_deferred("run")

func wait_for(fn: Callable, limit: int) -> bool:
	for i in limit:
		if fn.call(): return true
		if game.persist_blocked: return false
		await physics_frame
	return fn.call()

func place(point: Vector3) -> void:
	game.actor.global_position = point
	game.actor.velocity = Vector3.ZERO
	game.camera.global_position = point + Vector3(7,11,11)

func seed_goods(kind: String, tag: String, amount: int) -> void:
	for i in amount:
		assert(game.inventory.collect("qa-apron-" + tag + "-" + kind + "-" + str(i),kind))
	game.carry.sync(true)

func incoming() -> int:
	return game.carry.incoming("meat","meat")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var guard := QA.Profile.new()
	if not guard.configure(args):
		quit(2)
		return
	for arg: String in args:
		if arg.begins_with("--apron-case="): mode = arg.trim_prefix("--apron-case=")
	if change_scene_to_file("res://field_opening.tscn") != OK:
		quit(2)
		return
	await scene_changed
	game=current_scene
	await physics_frame
	var ledger = game.inventory
	checks["fresh staged profile"] = ledger.build_order.is_empty() and not game.persist_blocked
	for id: String in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2","camp_cooker"]:
		for kind: String in ledger.remaining(id):
			var count: int = ledger.remaining(id)[kind]
			seed_goods(kind,id,count)
			assert(ledger.payment(id,kind,false,count))
	game._apply_hearth(true,false)
	game._finish_purchase("camp_cooker")
	game._persist_world()
	place(Vector3(1.72,0,1.8))
	for i in 4: await physics_frame
	if mode == "moved":
		game.lakeshore.move_cooker(game.lakeshore.guard.global_position + Vector3(2.3,0,0))
	var input: Vector3 = game.lakeshore.apron_position()
	var output: Vector3 = game.lakeshore.output_apron_position()
	checks["both sites still in usable reach"] = game.lakeshore.at_cooker(input) and game.lakeshore.at_cooker(output)
	seed_goods("meat","first",1)
	place(input)
	if mode == "crossing":
		checks["input schedules one real packet"] = await wait_for(func(): return incoming()==1,120)
		place(output)
		for i in 72: await physics_frame
		checks["pending feed cancelled without loss or new output packet"] = incoming()==0 and ledger.carried.meat==1 and ledger.settlement.hoppers.meat==0
	elif mode == "manual":
		place(output)
		checks["output explicitly accepts Feed command"] = game.settlement_loop.works.request_machine("meat")
		checks["explicit feed still lands"] = await wait_for(func(): return ledger.settlement.hoppers.meat==1 and ledger.carried.meat==0,160)
	else:
		checks["input automatic feed lands once"] = await wait_for(func(): return ledger.settlement.hoppers.meat==1 and ledger.carried.meat==0,160)
		place(Vector3(1.72,0,1.8))
		checks["genuine cooked output produced"] = await wait_for(func(): return ledger.settlement.cooked==1,300)
		seed_goods("meat","reserve",1)
		place(output)
		checks["finished meal still collectible"] = await wait_for(func(): return ledger.settlement.held_meal==1,160)
		for i in 72: await physics_frame
		checks["pickup does not schedule or consume carried raw meat"] = incoming()==0 and ledger.carried.meat==1 and ledger.settlement.hoppers.meat==0 and ledger.settlement.cooked==1
	var final := {"raw":ledger.carried.meat,"hopper":ledger.settlement.hoppers.meat,"cooked":ledger.settlement.cooked,"held":ledger.settlement.held_meal,"in_flight":incoming()}
	checks["journal stayed writable"] = not game.persist_blocked
	print("APRON_PROBE ", JSON.stringify({"case":mode,"checks":checks,"final":final,"input":str(input),"output":str(output)}))
	await QA.drain_field_audio(self,game)
	game.queue_free()
	for i in 8: await process_frame
	quit(1 if checks.values().has(false) else 0)
