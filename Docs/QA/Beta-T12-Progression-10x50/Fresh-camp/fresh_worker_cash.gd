extends SceneTree
const QA = preload("res://tests/lifecycle_test_profile.gd")
var game
var checks := {}
var transitions := []
var durable_pickup_copy := false

func _initialize() -> void: call_deferred("run")

func leave_counter() -> bool:
	const HOME := Vector2(350, 440)
	const DEST := Vector3(2.85, 0, -4.30)
	var ev := InputEventScreenTouch.new()
	ev.index = 23
	ev.position = HOME
	ev.pressed = true
	game._input(ev)
	for n in 175:
		var delta: Vector3 = DEST - game.actor.global_position
		delta.y = 0
		if delta.length() < .32: break
		var right: Vector3 = game.camera.global_basis.x
		var toward := right.cross(Vector3.UP)
		var drag := InputEventScreenDrag.new()
		drag.index = 23
		drag.position = HOME + Vector2(delta.dot(right), delta.dot(toward)).normalized() * 75
		game._input(drag)
		await physics_frame
	var release := InputEventScreenTouch.new()
	release.index = 23
	release.position = HOME
	game._input(release)
	for n in 12: await physics_frame
	return not game.counter.at_service(game.actor.global_position) and not game.depot.at_loading_area(game.actor.global_position)

func state() -> Dictionary:
	var i = game.inventory
	var j: Dictionary = i.settlement
	return {"served":int(j.served),"earned":int(j.market.earned),"till":i.till_balance(),"worker":int(j.market.worker_cash),"house":int(j.house_cash),"pocket":int(j.pocket_cash),"phase":String(game.survivor.phase),"worker_at":str(game.survivor.actor.global_position),"at_counter":game.counter.at_service(game.survivor.actor.global_position),"at_depot":game.depot.at_loading_area(game.survivor.actor.global_position)}

func money(s: Dictionary) -> int:
	return s.till+s.worker+s.house+s.pocket

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var guard = QA.Profile.new()
	if not guard.configure(args) or change_scene_to_file("res://field_opening.tscn") != OK:
		quit(2)
		return
	await scene_changed
	game = current_scene
	for x in 4: await physics_frame
	var start := state()
	var profile := ""
	for arg in args:
		if arg.begins_with("--l1-disposable-profile="): profile = arg.trim_prefix("--l1-disposable-profile=")
	var i = game.inventory
	checks["earned rescue and original delivery token"] = not game.persist_blocked and i.settlement.rescued and i.settlement.worker_receipts.has("wood-91")
	checks["cash ledger balances initially"] = money(start)==start.earned
	if "--cold" in args:
		checks["old carried coin and new survivor deposit reopen separately"] = start.pocket==1 and start.house>0 and start.worker==0 and start.served>1 and i.settlement.level==1
		var original_house: int = start.house
		for x in 90: await physics_frame
		checks["restart does not immediately credit same coins again"] = state().house==original_house and state().pocket==1 and money(state())==state().earned
	elif "--midflight" in args:
		checks["three survivor-carried coins restored separately from player coin"] = start.worker==3 and start.pocket==1 and start.house==0 and start.till==0 and start.earned==4
		var before := start
		var conserved := true
		var banked := false
		for t in 4200:
			await physics_frame
			var now := state()
			conserved = conserved and money(now)==now.earned and now.pocket==1
			if now.house>before.house and before.worker-now.worker==now.house-before.house and now.at_depot:
				transitions.append({"tick":t,"before":before,"after":now})
				banked = now.house==3 and now.worker==0 and before.worker==3
				break
			before = now
			if game.persist_blocked: break
		checks["restarted worker resumes deposit of original three coins once"] = banked
		checks["cash conserved across restarted in-flight job"] = conserved
	else:
		checks["original player coin is carried and survivor has not collected"] = start.pocket==1 and start.house==0 and start.worker==0 and start.served==1
		checks["actual touch departure removes player from service and depot"] = await leave_counter()
		var conserved := true
		var player_clear := true
		var paid_on_counter := false
		var worker_pickup := false
		var worker_bank := false
		var previous := state()
		for t in 9600:
			await physics_frame
			var now := state()
			var player_at: Vector3 = game.actor.global_position
			player_clear = player_clear and not game.counter.at_service(player_at) and not game.depot.at_loading_area(player_at) and now.pocket==start.pocket
			conserved = conserved and money(now)==now.earned
			if now.served>previous.served and now.till>previous.till: paid_on_counter = true
			if now.worker>previous.worker and previous.till-now.till==now.worker-previous.worker and now.at_counter:
				worker_pickup = true
				if not durable_pickup_copy and not profile.is_empty():
					var src := profile.path_join("field-inventory-v1.json")
					var dst := profile.path_join("earned-survivor-cash-inflight.json")
					durable_pickup_copy = DirAccess.copy_absolute(src, dst) == OK
					if durable_pickup_copy:
						var envelope: Variant = JSON.parse_string(FileAccess.get_file_as_string(dst))
						var payload: Variant = envelope.get("payload",{})
						if payload is String: payload = JSON.parse_string(payload)
						durable_pickup_copy = payload is Dictionary and int(payload.settlement.market.worker_cash)==now.worker and int(payload.settlement.house_cash)==0 and int(payload.settlement.pocket_cash)==1
			if now.house>previous.house and previous.worker-now.worker==now.house-previous.house and now.at_depot: worker_bank = true
			if now.served!=previous.served or now.till!=previous.till or now.worker!=previous.worker or now.house!=previous.house:
				transitions.append({"tick":t,"before":previous,"after":now})
			previous = now
			if worker_bank or game.persist_blocked: break
		checks["second native customer pays onto counter"] = paid_on_counter
		checks["free-running survivor collects that cash at counter"] = worker_pickup
		checks["free-running survivor deposits at warehouse"] = worker_bank
		checks["player never serves, scoops, or banks during witness"] = player_clear
		checks["every tick conserves all earned cash"] = conserved
		checks["native disk save at worker pickup is independently recoverable"] = durable_pickup_copy
	print("T12_WORKER_CASH ",JSON.stringify({"checks":checks,"initial":start,"final":state(),"transitions":transitions,"player_at":str(game.actor.global_position),"persistence_blocked":game.persist_blocked}))
	await QA.drain_field_audio(self,game)
	game.queue_free()
	for x in 8: await process_frame
	quit(1 if checks.values().has(false) else 0)
