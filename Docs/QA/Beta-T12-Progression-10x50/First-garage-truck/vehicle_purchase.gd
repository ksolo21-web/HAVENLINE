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

const GARAGE:="snow_garage"
const TRUCK:="snow_truck"

func gather(wood:int,stone:int) -> bool:
	var start:Vector3=game.actor.position
	var south:=Vector3(0,0,2.65)
	var targets:Array[Vector3]=[]
	if start.x< -1.:targets.append(Vector3(-5.2,0,.72));targets.append(Vector3(-5.2,0,2.65))
	elif start.x>1.:targets.append(Vector3(5.2,0,2.65))
	targets.append_array([south,Vector3(0,0,7.0),Vector3(-2.0,0,8.0),Vector3(-2.3,0,10.35)])
	if not await walk_path(targets) or not await until(func():return stock("stone")>=stone,4400):return false
	if not await visit(Vector3(-5.17,0,9.15)) or not await until(func():return stock("wood")>=wood,6500):return false
	return await walk_path([Vector3(-2.5,0,7.4),Vector3(0,0,7.0),south])

func buy(id:String, approach:Array[Vector3]) -> bool:
	var anchor:Node3D=game.carry.receivers[id]
	var led=game.inventory
	print("T12_OFFER ",JSON.stringify({"name":id,"visible":anchor.is_visible_in_tree(),"position":str(anchor.global_position),"bill":led.remaining(id),"site_clear":game.snow_truck.can_build()}))
	if not await walk_path(approach):return false
	if not await visit(anchor.global_position):return false
	return await until(func():return led.complete(id),1300)

func result() -> void:
	var led=game.inventory
	checks["independent exact garage receipt"] = led.complete(GARAGE) and led.paid[GARAGE]=={"wood":18,"stone":12}
	checks["independent exact truck receipt and full initial health"] = led.complete(TRUCK) and led.paid[TRUCK]=={"wood":24,"stone":16} and game.snow_truck.state().purchases==1 and game.snow_truck.state().hp==game.snow_truck.MAX_HP
	checks["existing settlement progress conserved, no auto unlock or save stop"] = not game.persist_blocked and led.settlement.level==1 and led.settlement.house_cash>=4 and led.complete("saw_bench") and led.complete("quarry_drill") and led.settlement.truck_quote=="standard"
	checks["both pedestrian gates and full new truck parked visibly"] = game.gates.size()==2 and game.snow_truck.parked() and game.snow_truck.body.visible

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	var guard=QA.Profile.new()
	if not guard.configure(args) or change_scene_to_file("res://field_opening.tscn")!=OK:
		quit(2)
		return
	await scene_changed
	game=current_scene
	await sample(4)
	var led=game.inventory
	if "--reopen" in args:
		result()
	else:
		checks["earned workshop start, both vehicle receipts absent"] = not game.persist_blocked and led.complete("saw_bench") and led.complete("quarry_drill") and led.offer_open(GARAGE) and not led.offer_open(TRUCK)
		checks["real field harvesting supplied garage and truck"] = await gather(42,28)
		if checks.values().all(func(v):return v):
			checks["garage completes through native touch pad"] = await buy(GARAGE,[Vector3(5.1,0,2.65)])
		if checks.values().all(func(v):return v):
			checks["truck exposes the standard quote after the garage"] = led.offer_open(TRUCK) and led.remaining(TRUCK)=={"wood":24,"stone":16}
			checks["truck completes through native touch pad"] = await buy(TRUCK,[])
		if checks.values().all(func(v):return v):result()
	print("T12_FIRST_VEHICLE ",JSON.stringify({"checks":checks,"pid":OS.get_process_id(),"route":route,"ticks":ticks,"order":led.build_order,"stock":{"wood":stock("wood"),"stone":stock("stone")},"paid":{"garage":led.paid[GARAGE],"truck":led.paid[TRUCK]},"sha":FileAccess.get_sha256(guard._dir.path_join(game.FieldSave.PRIMARY))}))
	await QA.drain_field_audio(self,game)
	game.queue_free()
	for i in 8:await process_frame
	quit(1 if checks.values().has(false) else 0)
