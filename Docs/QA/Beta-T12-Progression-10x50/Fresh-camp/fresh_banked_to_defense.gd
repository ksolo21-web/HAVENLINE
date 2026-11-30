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

func sale_cash() -> int:
	var ledger = game.inventory
	return int(ledger.settlement.pocket_cash) + int(ledger.settlement.house_cash) + int(ledger.settlement.market.worker_cash) + ledger.till_balance()

func tower_axes() -> void:
	var ledger = game.inventory
	checks["same banked camp and survivor delivery"] = ledger.settlement.house_cash==1 and sale_cash()==1 and ledger.settlement.worker_receipts.has("wood-91") and ledger.settlement.served==1
	checks["review preview still legitimately unavailable after banking"] = not game.opening_hud.level_continue.is_visible_in_tree() and ledger.settlement.level == 1
	if checks.values().has(false): return
	checks["walked from stored camp to quarry via south gate"] = await walk_path([Vector3(-2.45,0,2.60),Vector3(0,0,2.55),Vector3(0,0,7.0),Vector3(-2.0,0,8.0),Vector3(-2.3,0,10.35)])
	if checks.values().has(false): return
	checks["mined stone for both actual offers"] = await until(func():return stock("stone")>=27,4200)
	if checks.values().has(false): return
	checks["walked toward extra-axes plot via south gate"] = await walk_path([Vector3(-2.0,0,8.0),Vector3(0,0,7.0),Vector3(0,0,2.7),Vector3(3.5,0,2.7),Vector3(7.6,0,2.9)])
	if checks.values().has(false): return
	checks["axes fully paid through native plot"] = await until(func():return ledger.complete("orbit_upgrade"),1600)
	if checks.values().has(false): return
	checks["walked to watchtower plot"] = await walk_path([Vector3(5.2,0,2.8),Vector3(5.2,0,-1.9),Vector3(7.25,0,-2.4),Vector3(8.0,0,-2.4)])
	if checks.values().has(false): return
	checks["watchtower fully paid through native plot"] = await until(func():return ledger.complete("watchtower"),1700)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var guard = QA.Profile.new()
	if not guard.configure(args) or change_scene_to_file("res://field_opening.tscn") != OK:
		quit(2)
		return
	await scene_changed
	game = current_scene
	await sample(4)
	var ledger = game.inventory
	var at_start: Vector3 = game.actor.global_position
	var before := stock("stone")
	var before_wood := stock("wood")
	var reopening: bool = "--tower-reopen" in args
	if not reopening: await tower_axes()
	if reopening or not checks.values().has(false):
		checks["ordered actual independent tower and axes receipts"] = not game.persist_blocked and ledger.build_order.find("orbit_upgrade") >= 0 and ledger.build_order.find("watchtower") > ledger.build_order.find("orbit_upgrade") and ledger.paid.orbit_upgrade=={"meat":4,"stone":6} and ledger.paid.watchtower=={"stone":10,"wood":12}
		checks["worker delivery, first sale and banked coin still conserved"] = ledger.settlement.worker_receipts.has("wood-91") and ledger.settlement.served>=1 and ledger.settlement.house_cash>=1 and sale_cash()==ledger.settlement.market.earned
		checks["no tower or axes purchase prematurely unlocked continue"] = not game.opening_hud.level_continue.is_visible_in_tree() and ledger.settlement.level==1
	print("T12_DEFENSE ",JSON.stringify({"checks":checks,"route":route,"start":str(at_start),"order":ledger.build_order,"paid":ledger.paid,"starting_stone":before,"ending_stone":stock("stone"),"starting_wood":before_wood,"ending_wood":stock("wood"),"ticks":ticks,"cold":reopening,"cash":sale_cash(),"worker_receipt":ledger.settlement.worker_receipts.has("wood-91")}))
	await QA.drain_field_audio(self,game)
	game.queue_free()
	for i in 8: await process_frame
	quit(1 if checks.values().has(false) else 0)
