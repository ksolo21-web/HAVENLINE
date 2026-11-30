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

func next_stages() -> void:
	var ledger = game.inventory
	checks["opened earned hearth"] = game.camp_active and ledger.build_order == ["center_hearth"]
	var routes := [Vector3(0,0,6.45), Vector3(-2.0,0,8.0), Vector3(-2.3,0,10.35)]
	for p: Vector3 in routes:
		if not await visit(p):
			checks["approached quarry by south gate"] = false
			return
	checks["approached quarry by south gate"] = true
	checks["acquired six starter stone"] = await until(func(): return ledger.carried.stone >= 6,2500)
	if not checks["acquired six starter stone"]: return
	checks["reached available pine"] = await visit(Vector3(-5.17,0,9.15))
	checks["harvested wood for expansion, starter and delivery"] = await until(func(): return ledger.carried.wood >= 23,4200)
	if not checks["harvested wood for expansion, starter and delivery"]: return
	routes = [Vector3(-2.5,0,7.2), Vector3(0,0,6.45), Vector3(0,0,2.45),Vector3(2.35,0,2.35), Vector3(2.6,0,-1.05)]
	for p: Vector3 in routes:
		if not await visit(p):
			checks["entered camp and reached expansion using the south gate"] = false
			return
	checks["entered camp and reached expansion using the south gate"] = true
	checks["purchased first expansion from gathered goods"] = await until(func(): return ledger.complete("expansion_1") and game.field_env.perimeter_stage >= 2,900)
	if not checks["purchased first expansion from gathered goods"]: return
	for p: Vector3 in [Vector3(2.4,0,2.6),Vector3(-2.45,0,2.6),Vector3(-2.50,0,-1.12)]:
		if not await visit(p):
			checks["walked from expansion to storehouse approach"] = false
			return
	checks["walked from expansion to storehouse approach"] = true
	checks["paid for starter storehouse after expansion"] = await until(func(): return ledger.complete("storage_wood") and game.depot.house.tier==1,1000)
	if not checks["paid for starter storehouse after expansion"]: return
	var reserve: int = ledger.carried.wood
	checks["departed apron before first storage delivery"] = reserve > 0 and await visit(Vector3(-2.25,0,1.05))
	checks["entered apron for storage"] = await visit(Vector3(-3.57,0,-1.16))
	checks["stored a real carried bundle after construction"] = await until(func(): return ledger.stored.wood > 0,720)
	checks["only three early purchases recorded"] = ledger.build_order == ["center_hearth","expansion_1","storage_wood"]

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
	if "--store-reopen" in args:
		checks["paid order and starter tier restore"] = not game.persist_blocked and ledger.build_order == ["center_hearth","expansion_1","storage_wood"] and game.depot.house.tier == 1
		checks["first wood receipt restores"] = ledger.stored.wood > 0 and ledger.paid.storage_wood.wood == 10 and ledger.paid.expansion_1.stone == 6
	elif "--next-stages" in args:
		await next_stages()
	elif "--reload-only" in args:
		checks["paid hearth from disk"] = not game.persist_blocked and ledger.build_order == ["center_hearth"] and ledger.paid.center_hearth.wood == 20
		checks["revealed camp from disk"] = game.camp_active
	else:
		checks["genuinely new isolated field"] = not game.persist_blocked and not FileAccess.file_exists(guard._dir.path_join(game.FieldSave.PRIMARY)) and ledger.build_order.is_empty() and ledger.carried.wood == 0
		checks["left camp through ordinary steering"] = await visit(Vector3(-2.5,0,5.7))
		checks["reached starter pine from its east"] = await visit(Vector3(-5.17,0,9.15))
		checks["earned initial hearth bill through harvesting and pickups"] = await until(func(): return ledger.carried.wood >= 20, 3600)
		if checks["earned initial hearth bill through harvesting and pickups"]:
			checks["returned by normal steering"] = await visit(Vector3(-2.5,0,5.7))
			checks["approached purchase floor through normal steering"] = await visit(Vector3(0,0,2.95))
			for slice in 7:
				if await until(func(): return ledger.complete("center_hearth") and game.camp_active, 60): break
				print("PAD_STATE ", JSON.stringify({"descriptor":game.context.descriptor,"exit_required":game.exit_required,"distance":game.Reach.plot_distance(game.field_env.buy_anchor,game.actor.global_position),"p":str(game.actor.global_position),"ready":game.field_ready,"visible":game.field_env.buy_anchor.visible,"timeout":game.reveal_countdown,"blocked":game.persist_blocked,"carry":game.carry.visit_target,"flights":game.carry.flights.size()}))
			checks["physical arrival paid once and camp revealed"] = ledger.complete("center_hearth") and game.camp_active
			checks["exact durable build order"] = ledger.build_order == ["center_hearth"] and ledger.paid.center_hearth.wood == 20 and not game.persist_blocked
	var witness := {"checks":checks,"route":route,"physics_ticks":ticks,"seconds":ticks/60.0,"carried":ledger.carried,"stored":ledger.stored,"order":ledger.build_order,"paid":ledger.paid}
	print("T12_OPENING ",JSON.stringify(witness))
	await QA.drain_field_audio(self,game)
	game.queue_free()
	for i in 8: await process_frame
	quit(1 if checks.values().has(false) else 0)
