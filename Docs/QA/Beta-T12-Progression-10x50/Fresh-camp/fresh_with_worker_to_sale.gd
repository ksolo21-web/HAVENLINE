extends SceneTree
const QA = preload("res://tests/lifecycle_test_profile.gd")
const HOME := Vector2(350, 440)
const ID := 23
var game
var checks := {}
var route := []
var ticks := 0

func _initialize() -> void: call_deferred("run")

func sample(n: int) -> void:
	for i in n:
		await physics_frame
		ticks += 1

func touch(down: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = ID
	ev.position = HOME
	ev.pressed = down
	game._input(ev)

func visit(to: Vector3) -> bool:
	touch(true)
	var reached := false
	for i in 255:
		var here: Vector3 = game.actor.global_position
		var delta := to - here
		delta.y = 0
		if delta.length() < .32:
			reached = true
			break
		var right: Vector3 = game.camera.global_basis.x
		var toward := right.cross(Vector3.UP)
		var stick := Vector2(delta.dot(right), delta.dot(toward)).normalized()
		var ev := InputEventScreenDrag.new()
		ev.index = ID
		ev.position = HOME + stick * 75
		game._input(ev)
		await sample(1)
	touch(false)
	await sample(12)
	route.append({"target":str(to),"reached":reached,"actual":str(game.actor.global_position),"tick":ticks})
	return reached

func until(condition: Callable, limit: int) -> bool:
	for n in limit:
		if condition.call(): return true
		if game.persist_blocked: return false
		await sample(1)
	return condition.call()

func walk_path(targets: Array[Vector3]) -> bool:
	for point in targets:
		if not await visit(point): return false
	return true

func stock(kind:String) -> int:
	return int(game.inventory.carried[kind]) + int(game.inventory.stored[kind])

func established_to_sale() -> void:
	var ledger = game.inventory
	checks["authentic existing first storage"] = not game.persist_blocked and ledger.build_order == ["center_hearth","expansion_1","storage_wood"] and ledger.stored.wood > 0 and ledger.settlement.rescued and ledger.settlement.worker_receipts.size() == 1 and ledger.settlement.worker_deliveries == 1
	checks["crossed south gate to quarry"] = await walk_path([Vector3(-2.52,0,2.65),Vector3(0,0,3.2),Vector3(0,0,7.0),Vector3(-2.0,0,8.0),Vector3(-2.3,0,10.35)])
	if not checks["crossed south gate to quarry"]: return
	checks["gathered native stone to cover three remaining bills"] = await until(func():return stock("stone")>=30,6000)
	if not checks["gathered native stone to cover three remaining bills"]: return
	checks["reached active pine"] = await visit(Vector3(-5.17,0,9.15))
	checks["gathered timber for both tiers, east and cooker"] = await until(func():return stock("wood")>=54,8100)
	if not checks["gathered timber for both tiers, east and cooker"]: return
	checks["returned to storehouse upgrade site"] = await walk_path([Vector3(-2.5,0,7.4),Vector3(0,0,7.0),Vector3(0,0,2.55),Vector3(-2.2,0,2.55),Vector3(-2.18,0,.65)])
	if not checks["returned to storehouse upgrade site"]: return
	checks["reinforced storehouse"] = await until(func():return ledger.complete("storage_stone") and game.depot.house.tier==2,1200)
	if not checks["reinforced storehouse"]: return
	checks["left and re-entered upgrade floor"] = await walk_path([Vector3(-2.40,0,2.60),Vector3(-2.18,0,.65)])
	checks["advanced storehouse"] = await until(func():return ledger.complete("storage_meat") and game.depot.house.tier==3,1200)
	if not checks["advanced storehouse"]: return
	checks["walked around hearth to east plot"] = await walk_path([Vector3(-2.2,0,2.55),Vector3(2.35,0,2.55),Vector3(2.6,0,-1.05)])
	checks["opened east with real gathered stock"] = await until(func():return ledger.complete("expansion_2") and game.field_env.perimeter_stage==3,1800)
	if not checks["opened east with real gathered stock"]: return
	checks["reached cooker purchase plot"] = await walk_path([Vector3(2.85,0,-3.75),Vector3(.55,0,-5.10)])
	checks["paid cooker"] = await until(func():return ledger.complete("camp_cooker") and game.lakeshore.available,1500)
	if not checks["paid cooker"]: return
	checks["had actual spare carried raw meat"] = ledger.carried.meat>0
	checks["reached input approach"] = await visit(game.lakeshore.apron_position())
	checks["cooked real meat"] = await until(func():return ledger.settlement.cooked>=1,850)
	checks["reached output approach"] = await visit(game.lakeshore.output_apron_position())
	checks["meal reached a genuine pickup or counter location"] = await until(func():return ledger.settlement.held_meal>0 or ledger.settlement.worker_meal>0 or ledger.settlement.counter_stock>0 or ledger.settlement.served>0,400)
	checks["reached customer service"] = await walk_path([Vector3(2.85,0,-4.30),game.counter.service_point.global_position])
	checks["paid order and one conserved coin"] = await until(func():return ledger.settlement.served>=1 and sale_cash()>=1,1000)

func sale_cash() -> int:
	var ledger = game.inventory
	return int(ledger.settlement.pocket_cash) + int(ledger.settlement.house_cash) + int(ledger.settlement.market.worker_cash) + ledger.till_balance()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var guard = QA.Profile.new()
	if not guard.configure(args):
		quit(2)
		return
	if change_scene_to_file("res://field_opening.tscn") != OK:
		quit(2)
		return
	await scene_changed
	game = current_scene
	await sample(4)
	var ledger = game.inventory
	if "--bank-after-sale" in args:
		checks["earned sale and rescue ready for banking"] = ledger.settlement.served==1 and sale_cash()==1 and ledger.settlement.worker_receipts.has("wood-91")
		checks["one coin leaves till by genuine pickup"] = await until(func():return ledger.till_balance()==0 and sale_cash()==1,360)
		if ledger.settlement.pocket_cash==1:
			checks["normal path to bank apron"] = await walk_path([Vector3(2.85,0,-4.3),Vector3(2.85,0,2.6),Vector3(-2.45,0,2.6),Vector3(-3.57,0,-1.16)])
		checks["sole coin banked without double credit"] = await until(func():return ledger.settlement.house_cash==1 and sale_cash()==1,4200)
	elif "--bank-reopen" in args:
		checks["authentic rescue, first sale, and banked cash survive restart"] = not game.persist_blocked and ledger.settlement.worker_receipts.has("wood-91") and ledger.settlement.served==1 and ledger.settlement.house_cash==1 and sale_cash()==1
	elif "--sale-reopen" in args:
		checks["paid sale and exactly one coin restore"] = not game.persist_blocked and ledger.settlement.served==1 and sale_cash()==1 and ledger.settlement.market.sold.meal==1 and ledger.settlement.rescued and ledger.settlement.worker_receipts.has("wood-91")
	else:
		await established_to_sale()
	var witness := {"checks":checks,"route":route,"physics_ticks":ticks,"seconds":ticks/60.0,"carried":ledger.carried,"stored":ledger.stored,"order":ledger.build_order,"paid":ledger.paid,"settlement":{"cooked":ledger.settlement.cooked,"served":ledger.settlement.served,"pocket_cash":ledger.settlement.pocket_cash,"till":ledger.till_balance(),"counter_stock":ledger.settlement.counter_stock,"worker_cash":ledger.settlement.market.worker_cash,"banked_cash":ledger.settlement.house_cash,"worker_first_delivery_retained":ledger.settlement.worker_receipts.has("wood-91"),"worker_deliveries":ledger.settlement.worker_deliveries}}
	print("T12_OPENING ",JSON.stringify(witness))
	await QA.drain_field_audio(self,game)
	game.queue_free()
	for i in 8: await process_frame
	quit(1 if checks.values().has(false) else 0)
