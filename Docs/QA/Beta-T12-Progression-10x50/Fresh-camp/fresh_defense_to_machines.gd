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

func production() -> void:
	var led = game.inventory
	checks["banked tower and axes camp is genuine"] = led.settlement.house_cash>=1 and led.complete("watchtower") and led.complete("orbit_upgrade") and led.settlement.worker_receipts.has("wood-91")
	checks["south gate to starter quarry"] = await walk_path([Vector3(5.2,0,-1.9),Vector3(5.2,0,2.65),Vector3(0,0,2.65),Vector3(0,0,7.0),Vector3(-2.0,0,8.0),Vector3(-2.3,0,10.35)])
	if checks.values().has(false): return
	checks["mined enough actual stone for machines and raw feed"] = await until(func():return stock("stone")>=21,5400)
	checks["to active pine"] = await visit(Vector3(-5.17,0,9.15))
	checks["harvest produced real wood for drill and feed"] = await until(func():return stock("wood")>=18,7000)
	if checks.values().has(false): return
	checks["walked to saw from south gate through west aisle"] = await walk_path([Vector3(-2.5,0,7.4),Vector3(0,0,7.0),Vector3(0,0,2.65),Vector3(-5.2,0,2.65),Vector3(-5.2,0,-4.85),Vector3(-8.44,0,-5.0)])
	if checks.values().has(false): return
	checks["saw completed through native plot"] = await until(func():return led.complete("saw_bench"),2000)
	if checks.values().has(false): return
	checks["entered actual saw input apron"] = await walk_path([Vector3(-5.2,0,-4.85),Vector3(-5.6,0,-5.38),game.processors.apron_position("wood")])
	if checks.values().has(false): return
	checks["saw produced at least one actual plank"] = await until(func():return led.settlement.processed_wood>=1,1100)
	checks["walked to unlock the drill"] = await walk_path([Vector3(-5.2,0,-4.85),Vector3(-5.2,0,.72),Vector3(-7.15,0,.70)])
	if checks.values().has(false): return
	checks["drill completed through native plot"] = await until(func():return led.complete("quarry_drill"),2000)
	if checks.values().has(false): return
	checks["entered actual drill input apron"] = await visit(game.processors.apron_position("stone"))
	if checks.values().has(false): return
	checks["drill produced at least one actual block"] = await until(func():return led.settlement.processed_stone>=1,1100)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var guard = QA.Profile.new()
	if not guard.configure(args) or change_scene_to_file("res://field_opening.tscn") != OK:
		quit(2)
		return
	await scene_changed
	game = current_scene
	await sample(4)
	var led = game.inventory
	var start: Vector3 = game.actor.global_position
	var cold: bool = "--machines-reopen" in args
	if not cold: await production()
	if cold or not checks.values().has(false):
		checks["exact independent machine receipts and durable production"] = not game.persist_blocked and led.paid.saw_bench == {"wood":14,"stone":6} and led.paid.quarry_drill == {"wood":10,"stone":12} and led.settlement.processed_wood>=1 and led.settlement.processed_stone>=1
		checks["first banked sale and worker still conserved"] = led.settlement.house_cash>=1 and led.settlement.served>=1 and led.settlement.worker_receipts.has("wood-91") and sale_cash()==led.settlement.market.earned
		checks["Continue remains unavailable without actual owl contact"] = led.settlement.owl_hits==0 and led.settlement.level==1 and not game.opening_hud.level_continue.is_visible_in_tree()
	print("T12_PRODUCTION ",JSON.stringify({"checks":checks,"route":route,"start":str(start),"order":led.build_order,"paid":{"saw":led.paid.saw_bench,"drill":led.paid.quarry_drill},"processed_wood":led.settlement.processed_wood,"processed_stone":led.settlement.processed_stone,"stock_wood":stock("wood"),"stock_stone":stock("stone"),"cold":cold,"ticks":ticks}))
	await QA.drain_field_audio(self,game)
	game.queue_free()
	for i in 8: await process_frame
	quit(1 if checks.values().has(false) else 0)
