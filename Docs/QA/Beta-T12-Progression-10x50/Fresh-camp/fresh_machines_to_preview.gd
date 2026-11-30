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

func visit(to: Vector3, tolerance:float=.32) -> bool:
	touch(true)
	var reached := false
	for i in 255:
		var here: Vector3 = game.actor.global_position
		var delta := to - here
		delta.y = 0
		if delta.length() < tolerance:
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

func owl_route() -> void:
	var led = game.inventory
	var house = game.depot.house
	var exchange = game.settlement_loop.exchange
	checks["earned production with current Continue not yet available"] = led.settlement.processed_wood>=1 and led.settlement.processed_stone>=1 and led.settlement.owl_hits==0 and not game.opening_hud.level_continue.is_visible_in_tree()
	if led.carried.meat<6:
		checks["from drill through aisle to storehouse exterior"] = await walk_path([Vector3(-5.25,0,.65),Vector3(-5.25,0,2.55),Vector3(-3.55,0,2.45), game.depot.apron.global_position])
		if checks.values().has(false): return
		checks["entered the actual warehouse doorway and center aisle"] = await visit(house.to_global(Vector3(0,0,1.2)),.09) and await visit(house.to_global(Vector3(0,0,.20)),.09)
		if checks.values().has(false): return
		checks["picked up raw meat from its physical stocked bay"] = await visit(exchange.pickup_position("meat"),.09) and await until(func():return led.carried.meat>=6,120)
		if checks.values().has(false): return
		checks["walked out with supplies"] = await visit(house.to_global(Vector3(0,0,.20)),.09) and await visit(house.to_global(Vector3(0,0,1.30)),.09) and await visit(game.depot.apron.global_position,.14)
		if checks.values().has(false): return
	checks["reached owl roost through the open south gate"] = await walk_path([Vector3(-3.55,0,2.55),Vector3(0,0,2.65),Vector3(0,0,7.0),Vector3(2.,0,7.55),Vector3(3.15,0,8.15)])
	if checks.values().has(false): return
	checks["owl unlocked with actual delivered meat"] = await until(func():return game.owl.Crew.owns_owl(led.settlement),900)
	if checks.values().has(false): return
	for at in [Vector3(3.4,0,9.6),Vector3(.6,0,9.6),Vector3(3.1,0,7.8),Vector3(4.2,0,7.0)]:
		if led.settlement.owl_hits>0: break
		await visit(at)
		await until(func():return led.settlement.owl_hits>0,750)
	checks["real owl contact earned in normal encounter simulation"] = led.settlement.owl_hits>0 and game.events.any(func(event):return event.event=="owl_hit")
	checks["actual owl contact made the Continue button appear"] = led.settlement.owl_hits>0 and await until(func():return game.opening_hud.level_continue.is_visible_in_tree() and not game.opening_hud.level_continue.disabled,120)

func tap_continue(profile_path:String, interrupted:bool=false) -> void:
	var button:Button = game.opening_hud.level_continue
	checks["earned Continue ready after cold restart"] = button.is_visible_in_tree() and not button.disabled and game.inventory.settlement.level==1
	if checks.values().has(false):return
	var Store = preload("res://field_save.gd")
	var primary := profile_path.path_join(Store.PRIMARY)
	var lock_path: String = profile_path.path_join(Store.LOCK)
	var before_hash := ""
	var owner_file := lock_path.path_join("owner-"+str(OS.get_process_id()))
	if interrupted:
		game.set_physics_process(false)
		before_hash=FileAccess.get_sha256(primary)
		if DirAccess.make_dir_absolute(lock_path)!=OK:
			checks["exclusive QA save lock created"]=false
			return
		var marker:=FileAccess.open(owner_file,FileAccess.WRITE)
		if marker==null:
			DirAccess.remove_absolute(lock_path)
			checks["exclusive QA save lock created"]=false
			return
		marker.close()
		checks["exclusive QA save lock created"]=true
	for state:bool in [true,false]:
		var ev := InputEventScreenTouch.new()
		ev.index=9
		ev.position=button.get_global_rect().get_center()
		ev.pressed=state
		game._input(ev)
		await sample(1)
	if interrupted:
		checks["write failure kept level 1 and original save byte-identical"] = game.persist_blocked and game.inventory.settlement.level==1 and FileAccess.get_sha256(primary)==before_hash
		checks["test save lock released cleanly"] = DirAccess.remove_absolute(owner_file)==OK and DirAccess.remove_absolute(lock_path)==OK
		return
	checks["tapping real Continue advances preview once"] = game.inventory.settlement.level==2 and not game.opening_hud.level_continue.is_visible_in_tree()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var guard = QA.Profile.new()
	if not guard.configure(args) or change_scene_to_file("res://field_opening.tscn") != OK:
		quit(2)
		return
	await scene_changed
	game = current_scene
	await sample(4)
	var led=game.inventory
	var at_start:Vector3=game.actor.global_position
	var phase: String = "reopen" if "--preview-reopen" in args else ("interrupted" if "--continue-interrupted" in args else ("continue" if "--continue" in args else "owl"))
	match phase:
		"owl": await owl_route()
		"continue","interrupted": await tap_continue(guard._dir,phase=="interrupted")
		"reopen":
			checks["cold restored earned Level 2"] = not game.persist_blocked and led.settlement.level==2
			checks["same scene displays the current Level 2 preview"] = game.opening_hud.chapter_detail.is_visible_in_tree() and game.opening_hud.chapter_detail.text=="Camp  ·  Level 2" and not game.opening_hud.level_continue.is_visible_in_tree()
	if not checks.values().has(false):
		checks["same physical production and first worker receipt retained"] = led.settlement.processed_wood>=4 and led.settlement.processed_stone>=1 and led.settlement.worker_receipts.has("wood-91") and led.settlement.owl_hits>0
		checks["sales proceeds conserved and prior bank remains"] = sale_cash()==led.settlement.market.earned and led.settlement.house_cash>=1
	var evs:Array = game.events.filter(func(e):return e.event in ["owl_hit","owl_equip","level_complete"])
	print("T12_OWL_AND_PREVIEW ",JSON.stringify({"checks":checks,"phase":phase,"start":str(at_start),"route":route,"ticks":ticks,"meat_carried":led.carried.meat,"meat_stored":led.stored.meat,"owl_meat":led.settlement.owl_meat,"owl_hits":led.settlement.owl_hits,"paid":led.build_order,"legacy_level2":led.legacy_level2,"level":led.settlement.level,"events":evs,"chapter":game.opening_hud.chapter_detail.text}))
	await QA.drain_field_audio(self,game)
	game.queue_free()
	for i in 8: await process_frame
	quit(1 if checks.values().has(false) else 0)
