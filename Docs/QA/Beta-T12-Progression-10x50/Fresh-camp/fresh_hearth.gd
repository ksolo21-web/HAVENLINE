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
		if delta.length() < .17:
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
	if "--reload-only" in args:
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
