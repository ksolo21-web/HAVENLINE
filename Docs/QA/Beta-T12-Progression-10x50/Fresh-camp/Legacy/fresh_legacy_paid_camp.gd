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

func walk_path(points: Array[Vector3]) -> bool:
	for p in points:
		if not await visit(p): return false
	return true

func wealth(kind:String) -> int:
	return int(game.inventory.carried[kind])+int(game.inventory.stored[kind])

func recover_stone(target:int) -> bool:
	var ledger = game.inventory
	if wealth("stone")>=target:return true
	if game.field_env.is_inside_camp(game.actor.global_position):
		if not await walk_path([Vector3(2.35,0,2.55),Vector3(0,0,2.55),Vector3(0,0,7.0)]):return false
	if not await walk_path([Vector3(-7.9,0,7.05),Vector3(-7.88,0,3.0)]): return false
	var rock: Node3D = game.resource_rock
	for attempt in 74:
		if wealth("stone")>=target:break
		var drop_pos := Vector3.INF
		for item: Dictionary in game.drops.values():
			if item.kind=="stone" and item.at.distance_to(rock.global_position)<3.5:
				drop_pos=item.at
				break
		if drop_pos.is_finite():
			await visit(drop_pos)
			await sample(40)
			continue
		var angle := .38 + (attempt%5)*.24
		var offset := Vector3(-cos(angle),0.,sin(angle))*(1.50+(attempt%4)*.27)
		await visit(rock.global_position + offset)
		await until(func():return rock.phase=="mined",240)
	return wealth("stone")>=target

func build_paid_camp() -> void:
	var ledger = game.inventory
	checks["native starter store, live rescue and worker delivery available"] = not game.persist_blocked and ledger.build_order==["center_hearth","expansion_1","storage_wood"] and ledger.settlement.rescued and ledger.settlement.worker_deliveries>=1
	checks["harvested stone for all old paid upgrades"] = await recover_stone(34)
	if not checks["harvested stone for all old paid upgrades"]: return
	checks["walked to additional old pine"] = await walk_path([Vector3(-6.1,0,7.1),Vector3(-5.17,0,9.15)])
	checks["harvested wood for camp and workshop"] = await until(func():return wealth("wood")>=48,9000)
	if not checks["harvested wood for camp and workshop"]: return
	checks["camp entry and walked to depot upgrade"] = await walk_path([Vector3(-2.5,0,7.2), Vector3(0,0,6.45), Vector3(0,0,2.45),Vector3(-2.45,0,2.6),Vector3(-2.55,0,-1.18)])
	if not checks["camp entry and walked to depot upgrade"]: return
	checks["paid mineral store tier"] = await until(func():return ledger.complete("storage_stone") and game.depot.house.tier==2,1000)
	if not checks["paid mineral store tier"]: return
	checks["left and reentered depot upgrade footprint"] = await walk_path([Vector3(-2.25,0,1.05),Vector3(-2.55,0,-1.18)])
	checks["paid advanced tier"] = await until(func():return ledger.complete("storage_meat") and game.depot.house.tier==3,1000)
	if not checks["paid advanced tier"]: return
	checks["walked to east expansion"] = await walk_path([Vector3(-2.45,0,2.6),Vector3(2.45,0,2.6),Vector3(2.6,0,-1.05)])
	checks["paid east expansion"] = await until(func():return ledger.complete("expansion_2") and game.field_env.perimeter_stage==3,1200)
	if not checks["paid east expansion"]: return
	checks["walked to axes"] = await walk_path([Vector3(2.55,0,2.6),Vector3(7.6,0,2.9)])
	checks["old axes purchased"] = await until(func():return ledger.complete("orbit_upgrade"),1000)
	if not checks["old axes purchased"]:return
	checks["walked to tower"] = await walk_path([Vector3(8.1,0,1.8),Vector3(8.10,0,-2.40)])
	checks["old tower purchased"] = await until(func():return ledger.complete("watchtower"),1000)
	checks["only original eight offers paid, still level 1"] = ledger.build_order.size()==8 and ledger.settlement.level==1 and not game.persist_blocked

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var guard = QA.Profile.new()
	if not guard.configure(args) or change_scene_to_file("res://field_opening.tscn") != OK:
		quit(2)
		return
	await scene_changed
	game=current_scene
	await sample(4)
	var ledger = game.inventory
	if "--cold" in args:
		checks["eight genuine old offers restore"] = not game.persist_blocked and ledger.build_order.size()==8 and ledger.complete("watchtower") and ledger.complete("orbit_upgrade")
		checks["real rescue, delivery and owl contact are still recorded"] = ledger.settlement.rescued and ledger.settlement.worker_deliveries>0 and ledger.settlement.owl_hits>0
	else:
		await build_paid_camp()
	print("T12_LEGACY_CAMP ",JSON.stringify({"checks":checks,"route":route,"ticks":ticks,"carried":ledger.carried,"stored":ledger.stored,"paid":ledger.paid,"order":ledger.build_order,"settlement":ledger.settlement}))
	await QA.drain_field_audio(self,game)
	game.queue_free()
	for i in 8: await process_frame
	quit(1 if checks.values().has(false) else 0)
