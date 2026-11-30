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

func enter_button() -> void:
	var button: Button = game.opening_hud.level_continue
	var e := InputEventScreenTouch.new()
	e.index = 7
	e.position=button.get_global_rect().get_center()
	e.pressed=true
	game._input(e)
	e.pressed=false
	game._input(e)
	await sample(6)

func earn_original_gates() -> void:
	var j: Dictionary = game.inventory.settlement
	checks["exact eight genuine offer purchases and earlier owl contact"] = game.inventory.build_order.size()==8 and j.rescued and j.worker_deliveries>0 and j.owl_hits>0 and j.level==1
	if not checks["exact eight genuine offer purchases and earlier owl contact"]: return
	checks["moved to native old stone processor apron"] = await walk_path([Vector3(6.5,0,-2.4),Vector3(6.6,0,-4.6),Vector3(7.8,0,-4.8),game.processors.APRONS.stone])
	if not checks["moved to native old stone processor apron"]:return
	checks["completed old stone production by reaching its actual apron"] = await until(func():return game.inventory.settlement.processed_stone>0,780)
	if not checks["completed old stone production by reaching its actual apron"]:return
	checks["walked to cooker input through north workshop aisle"] = await walk_path([Vector3(7.8,0,-4.5),Vector3(1.2,0,-4.5),game.lakeshore.APRON])
	if not checks["walked to cooker input through north workshop aisle"]:return
	checks["one produced meal is waiting"] = await until(func():return game.inventory.settlement.cooked>0,960)
	if not checks["one produced meal is waiting"]:return
	checks["moved from cooker inlet to the outlet"] = await walk_path([Vector3(1.23,0,-4.55),Vector3(-1.0,0,-4.55),game.lakeshore.OUTPUT_APRON])
	if not checks["moved from cooker inlet to the outlet"]:return
	checks["collected prepared meal at outlet"] = await until(func():return game.inventory.settlement.held_meal>0,580)
	if not checks["collected prepared meal at outlet"]:return
	checks["reached old wooden worktop"] = await walk_path([Vector3(-1.05,0,-4.52),Vector3(-3.2,0,-4.52),game.processors.APRONS.wood])
	if not checks["reached old wooden worktop"]:return
	checks["completed old wood production by reaching its actual apron"] = await until(func():return game.inventory.settlement.processed_wood>0,650)
	if not checks["completed old wood production by reaching its actual apron"]:return
	checks["walked the prepared meal to the old customer counter"] = await walk_path([Vector3(-3.2,0,-4.6),Vector3(2.8,0,-4.6),game.counter.service_point.global_position])
	if not checks["walked the prepared meal to the old customer counter"]:return
	checks["received native first payment and earned old Continue"] = await until(func():return game.inventory.settlement.served>0 and game.opening_hud.level_continue.visible,1550)
	checks["readiness did not automatically change level"] = game.inventory.settlement.level==1

func recover_forward(folder:String, input:Dictionary, saving:bool) -> void:
	var inv = game.inventory
	var j: Dictionary = inv.settlement
	var old_j: Dictionary = input.get("settlement",{})
	var expected: Dictionary = old_j
	var previous_version: int = int(input.get("version",0))
	checks["active game opens with true legacy Level 2 and no second Continue"] = not game.persist_blocked and inv.legacy_level2 and j.level==2 and not game.opening_hud.level_continue.visible
	checks["all eight paid offers remain, no new machine grant"] = inv.build_order==input.build_order and inv.build_order.size()==8 and not inv.complete("camp_cooker") and not inv.complete("saw_bench") and not inv.complete("quarry_drill")
	checks["earned worker, production, customer and owl counts retained"] = j.worker_receipts==expected.worker_receipts and ["worker_deliveries","processed_wood","processed_stone","cooked","served","owl_hits"].all(func(k):return int(j[k])==int(expected[k]))
	checks["existing en-route worker load and stocked hoppers retained"] = j.worker_supply==expected.worker_supply and j.worker_carry_token==expected.worker_carry_token and ["wood","stone","meat"].all(func(k):return int(j.hoppers[k])==int(expected.hoppers[k]))
	checks["previously equipped owl remains equipped without a new meat purchase"] = bool(j.owl_legacy) and int(j.owl_meat)==0
	checks["old owned sale becomes banked cash once with no duplicate elsewhere"] = j.house_cash==j.served and j.market.earned==j.served and j.pocket_cash==0 and j.market.worker_cash==0 and inv.till_balance()==0
	checks["load starts from the expected native envelope version"] = previous_version==(6 if saving else 14)
	if not saving or game.persist_blocked: return
	game.notification(NOTIFICATION_APPLICATION_PAUSED)
	var next := read_payload(folder)
	checks["application pause writes an authenticated current-format checkpoint"] = not game.persist_blocked and int(next.get("version",0))==14 and next.get("legacy_level2",false) and next.get("settlement",{}).get("level",0)==2
	checks["pause created no new sale credit"] = next.get("settlement",{}).get("house_cash",-1)==j.served

func read_payload(folder:String) -> Dictionary:
	var packet: Variant = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("field-inventory-v1.json")))
	if not packet is Dictionary or not packet.get("payload") is String or packet.payload.sha256_text()!=packet.get("sha256",""):return {}
	var payload: Variant = JSON.parse_string(packet.payload)
	return payload if payload is Dictionary else {}

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var g = QA.Profile.new()
	if not g.configure(args):
		quit(2)
		return
	var original := read_payload(g._dir)
	if change_scene_to_file("res://field_opening.tscn") != OK:
		quit(2)
		return
	await scene_changed
	game = current_scene
	await sample(4)
	var inventory = game.inventory
	if "--forward" in args or "--forward-cold" in args:
		recover_forward(g._dir,original,"--forward" in args)
	elif "--not-continued" in args:
		var j: Dictionary = inventory.settlement
		checks["original game never committed Continue in this control input"] = int(original.version)==6 and int(original.settlement.level)==1 and int(original.settlement.served)==1 and original.build_order.size()==8
		checks["current reader does not grant or offer Level 2 merely from earlier requirements"] = not game.persist_blocked and not inventory.legacy_level2 and j.level==1 and not game.opening_hud.level_continue.visible
		checks["declining unearned Level 2 still preserves the earned sale and receipts"] = j.house_cash==1 and j.served==1 and j.owl_hits==int(original.settlement.owl_hits) and j.worker_receipts==original.settlement.worker_receipts
	elif "--serve-only" in args:
		var j: Dictionary = inventory.settlement
		checks["authentic cold old camp already holds meal and both workshop receipts"] = not game.persist_blocked and inventory.build_order.size()==8 and j.cooked>0 and j.held_meal==1 and j.processed_wood>0 and j.processed_stone>0 and j.owl_hits>0 and j.worker_deliveries>0 and j.served==0
		checks["walked to old customer marker through east aisle"] = await walk_path([Vector3(-1.1,0,-3.1),Vector3(2.8,0,-3.1),Vector3(2.8,0,-5.2),game.counter.service_point.global_position])
		if checks["walked to old customer marker through east aisle"]:
			checks["received first genuine customer payment and old Continue"] = await until(func():return inventory.settlement.served==1 and game.opening_hud.level_continue.visible,1550)
			checks["did not auto-advance on first sale"] = inventory.settlement.level==1
	elif "--continue" in args:
		checks["native old Level 1 Continue visible from earned receipts"] = not game.persist_blocked and inventory.settlement.level==1 and game.opening_hud.level_continue.visible
		if checks["native old Level 1 Continue visible from earned receipts"]:
			await enter_button()
			checks["ordinary touch opens exactly Level 2"] = inventory.settlement.level==2 and not game.opening_hud.level_continue.visible and inventory.build_order.size()==8
	elif "--cold" in args:
		checks["genuine receipt profile restores as an already-earned Level 2"] = not game.persist_blocked and inventory.settlement.level==2 and inventory.build_order.size()==8 and not game.opening_hud.level_continue.visible
		checks["original sold, workshop, worker and owl receipts preserved"] = inventory.settlement.served>0 and inventory.settlement.processed_wood>0 and inventory.settlement.processed_stone>0 and inventory.settlement.rescued and inventory.settlement.worker_deliveries>0 and inventory.settlement.owl_hits>0
	else:
		await earn_original_gates()
	var legacy: Variant = inventory.get("legacy_level2")
	print("T12_LEGACY_PREVIEW ",JSON.stringify({"checks":checks,"route":route,"ticks":ticks,"carried":inventory.carried,"stored":inventory.stored,"order":inventory.build_order,"journal":inventory.settlement,"legacy_level2":legacy,"level_continue":game.opening_hud.level_continue.visible,"persistence_blocked":game.persist_blocked}))
	await QA.drain_field_audio(self,game)
	game.queue_free()
	for n in 8: await process_frame
	quit(1 if checks.values().has(false) else 0)
