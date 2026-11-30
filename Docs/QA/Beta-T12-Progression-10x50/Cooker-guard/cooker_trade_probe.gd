extends SceneTree
const QA = preload("res://tests/lifecycle_test_profile.gd")
var game
var checks := {}
var mode := "trade-write"
var folder := ""
const Save = preload("res://field_save.gd")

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

func trade_phase() -> void:
	var ledger = game.inventory
	if mode=="trade-write":
		place(game.lakeshore.apron_position())
		checks["one input cooked without seeded output"] = await wait_for(func(): return ledger.settlement.cooked==1,500)
		place(game.lakeshore.output_apron_position())
		checks["one meal collected"] = await wait_for(func(): return ledger.settlement.held_meal==1,200)
		place(game.counter.service_point.global_position)
		checks["ordinary counter visit persisted one offered meal"] = await wait_for(func(): return ledger.settlement.counter_stock==1 and ledger.settlement.held_meal==0,300)
		var file := folder.path_join(Save.PRIMARY)
		var before := FileAccess.get_file_as_bytes(file)
		var dir := DirAccess.open(folder)
		checks["lock acquired before payment"] = dir.make_dir(Save.LOCK)==OK
		var owner := "owner-" + str(OS.get_process_id())
		var stream := FileAccess.open(folder.path_join(Save.LOCK).path_join(owner),FileAccess.WRITE)
		stream.close()
		checks["attempted sale encountered real write lock"] = await wait_for(func(): return game.persist_blocked,900)
		checks["rollback retains meal and does not duplicate currency"] = ledger.settlement.counter_stock==1 and ledger.settlement.served==0 and ledger.till_balance()==0
		checks["failed payment left saved bytes unchanged"] = FileAccess.get_file_as_bytes(file)==before
		dir.remove(Save.LOCK + "/" + owner)
		dir.remove(Save.LOCK)
	elif mode=="trade-retry":
		checks["cold restore has stocked meal, no paid order"] = ledger.settlement.counter_stock==1 and ledger.settlement.served==0 and ledger.till_balance()==0
		place(game.counter.service_point.global_position)
		checks["exactly one meal spent and one coin enters till"] = await wait_for(func(): return ledger.settlement.served==1 and ledger.till_balance()==1,1200)
		checks["same order cannot be paid twice"] = not game.serve_meal(1)
		checks["coin picked up once after counter animation"] = await wait_for(func(): return ledger.settlement.pocket_cash==1 and ledger.till_balance()==0,300)
		checks["served stock and earnings conserved"] = ledger.settlement.served==1 and ledger.settlement.counter_stock==0 and ledger.settlement.market.sold.meal==1 and ledger.settlement.pocket_cash==1
	elif mode=="trade-reopen":
		checks["cold reopen preserved paid order and earned pocket cash"] = ledger.settlement.served==1 and ledger.settlement.pocket_cash==1 and ledger.till_balance()==0 and ledger.settlement.market.sold.meal==1 and not game.serve_meal(1)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var guard := QA.Profile.new()
	if not guard.configure(args):
		quit(2)
		return
	for arg: String in args:
		if arg.begins_with("--apron-case="): mode = arg.trim_prefix("--apron-case=")
	folder=guard._dir
	if change_scene_to_file("res://field_opening.tscn") != OK:
		quit(2)
		return
	await scene_changed
	game=current_scene
	await physics_frame
	var ledger = game.inventory
	if mode=="trade-write":
		checks["fresh staged profile"] = ledger.build_order.is_empty() and not game.persist_blocked
		for id: String in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2","camp_cooker"]:
			for kind: String in ledger.remaining(id):
				var count: int = ledger.remaining(id)[kind]
				seed_goods(kind,id,count)
				assert(ledger.payment(id,kind,false,count))
		game._apply_hearth(true,false)
		game._finish_purchase("camp_cooker")
		game._persist_world()
		seed_goods("meat","first",1)
	await trade_phase()
	var observed := {"served":ledger.settlement.served,"counter_stock":ledger.settlement.counter_stock,"till":ledger.till_balance(),"pocket":ledger.settlement.pocket_cash,"cooked":ledger.settlement.cooked}
	print("TRADE_PROBE ", JSON.stringify({"case":mode,"checks":checks,"observed":observed}))
	await QA.drain_field_audio(self,game)
	game.queue_free()
	for i in 8: await process_frame
	quit(1 if checks.values().has(false) else 0)
