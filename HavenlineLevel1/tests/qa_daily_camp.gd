extends "res://tests/qa_world_orders_field.gd"
## Start with the same live L10 save and real offline Continue as the long replay.
const Jobs = preload("res://store/field_jobs.gd")
const Service = preload("res://store/store_service.gd")

func play() -> void:
	var world = chapter_end()
	var sequence = world.settlement_loop.completion
	var dock = world.opening_hud.camp_dock
	dock.choose("daily_goals")
	check(not dock.planning_open() and Jobs.away_cap(book) == 0,"no early unlocks")
	world.settlement_loop.check_completion()
	for i in 400:
		sequence.advance(1.0/60.0)
		if sequence.can_admit(): break
		if i%60==0: await process_frame
	var hud = world.opening_hud
	world._refresh_hud_field(false)
	check(hud.complete_rewards.visible and hud.complete_rewards.text.contains("daily goals") and sequence.grants.is_empty(),"local guidance without unconfirmed rewards")
	check(not hud.level_complete_panel.get_global_rect().intersects(hud.quality.get_global_rect()),"chapter summary clears Settings")
	check(world.enter_next_level() and book.settlement.level == 11,"enter L11 offline")
	await process_frame
	var first := Orders.ledger(book)
	check(first.day > 0 and first.goals == {"order":1,"work":1,"raid":1},"bank starts on admission")
	check(Orders.inspect(read(world._capture_save().state)).day == first.day,"day persists")
	var initial := book.snapshot().duplicate(true)
	# Preview saves can have a current level with no late-game ledger.
	book.world_state.erase(Orders.KEY)
	Jobs.arrive(world)
	check(not book.world_state.has(Orders.KEY), "opening a parked campaign does not issue work receipts")
	book.world_state[Orders.KEY] = first
	Jobs.arrive(world,(int(first.day)+1)*86400)
	check(first.goals.work == 2, "existing bank advances without an away interval")
	check(book.restore(initial), "restore admission after clock check")
	await _return_trip(world)
	check(book.restore(initial),"restart before first payment")
	world.carry.sync()
	await _build(world)
	await _jerky(world)
	await Session.drain_field_audio(self,world)
	world.queue_free()
	await process_frame
	print("DAILY_CAMP checks=",checks," failed=",failed)
	quit(int(failed))

func _return_trip(world) -> void:
	var dock = world.opening_hud.camp_dock
	var start := int(Orders.ledger(book).day)*86400+60
	Jobs.depart(world)
	var departure := int(book.world_state[Service.KEY].away_since)
	Jobs.depart(world)
	check(departure > 0 and book.world_state[Service.KEY].away_since == departure,"pause records one departure")
	book.world_state[Service.KEY].away_since = start
	check(book.restore(book.snapshot()),"restore pending departure")
	var before := book.stored.duplicate()
	var rates := Orders.rates(book,world.encounters)
	var raid: Dictionary = world.encounters.raids.clock.snapshot()
	var served := int(book.settlement.served)
	Jobs.arrive(world,start+86400*5)
	for i in 4: await process_frame
	var report: Dictionary = world.get_meta("away_report",{})
	check(report.get("credited") == 28800 and not report.delivery.is_empty(),"8h capped receipt")
	for kind in rates:
		var expected := floori(240.0*float(rates[kind])) if book.storage_open(kind) else 0
		check(book.stored[kind]-before[kind] == expected and report.delivery.get(kind,0)==expected,"exact half rate " + kind)
	check(raid == world.encounters.raids.clock.snapshot() and book.settlement.served == served,"no raids or deliveries")
	check(dock.planning_open() and dock.planning_panel.page == "away_report","return summary")
	check(int(report.elapsed) > report.credited and not ready(), "truncation does not finish work")
	if dock.planning_open():
		dock.planning_panel.hide()
		await process_frame
	var credited := book.stored.duplicate()
	check(book.restore(book.snapshot()),"load after away")
	Jobs.arrive(world,start+86400*6)
	check(book.stored==credited and not dock.planning_open(),"no second grant")
	var state := Orders.ledger(book)
	check(state.goals == {"order":3,"work":3,"raid":3},"nine goals after absence")
	for kind in ["order","work","raid"]:
		for i in 4: Orders.goal(book,kind)
	Orders.roll_day(state,start+86400*7)
	check(state.earned_goals == 9 and state.goals == {"order":0,"work":0,"raid":0},"pending rewards reserve bank space")
	check(not Orders.claim_goal(book,world.carry) and state.earned_goals==9,"nothing due keeps reward banked")
	book.world_state[Service.KEY].away_since = start
	Jobs.arrive(world,start-1)
	check(book.stored==credited and book.world_state[Service.KEY].away_since==0,"backwards clock credits nothing")

func _build(world) -> void:
	var dock = world.opening_hud.camp_dock
	dock.choose(Orders.KEY)
	var panel = dock.planning_panel
	var stage := 0
	check(not world.smokehouse, "no free building")
	for id in ["smokehouse_step1","smokehouse_step2","smokehouse"]:
		var due := Orders.due(11,Orders.ledger(book))
		for kind in due: supply(kind,due[kind])
		panel._fund(id)
		stage += 1
		check(world.smokehouse and world.smokehouse.stage == stage, "paid stage %d" % stage)
		if not world.smokehouse: break
		check(world.smokehouse.position == Vector3(14,0,1) and world.smokehouse.footprint in world.camp_layout.obstacles(),"authored solid")
		check(world.smokehouse.shell.get_node("Roof").visible == (stage==3),"roof waits for final payment")
		check(read(book.snapshot()) != null,"stage restores")
	var finished := book.snapshot()
	var original = world.smokehouse
	world.smokehouse = null
	original.free()
	world.camp_layout.set_smokehouse(Rect2())
	check(book.restore(finished),"paid stages load")
	world._sync_smokehouse()
	check(world.smokehouse and world.smokehouse.stage == 3 and world.smokehouse.rack != null, "fully paid site returns after restart")
	panel.hide()
	await process_frame
	world.world_map.data.refresh()
	var pin: Dictionary = world.world_map.data.markers.get("smokehouse",{})
	check(pin.get("at") == Vector2(14,1) and not world.smokehouse.footprint.has_point(Vector2(pin.goal.x,pin.goal.z)),"map points to the apron")
	var route = world.world_map.data.exterior
	route.configure(world,world.layout.actor_radius)
	check(not world.field_env.travel_clear(Vector3(14,0,4),Vector3(14,0,-2),0.2),"physical site blocks direct travel")
	var detour: PackedVector2Array = route.route(Vector2(14,4),Vector2(14,-2))
	check(detour.size() > 1 and detour[-1].is_equal_approx(Vector2(14,-2)),"walk around the smokehouse")
	dock.choose("daily_goals")
	panel = dock.planning_panel
	for i in 4: await process_frame
	check(panel.page == "daily_goals" and panel.visible,"Build opens daily goals")
	check(Orders.ledger(book).earned_goals == 1,"one work goal despite three stages")
	var timber := int(book.stored.wood)
	var claim: Button
	for child in panel.rows.get_children():
		if child is Button and child.text == "Claim one reward": claim = child
	check(claim != null,"daily claim control")
	if claim:
		panel.scroll.ensure_control_visible(claim)
		await process_frame
		tap(panel,claim)
		await process_frame
	check(Orders.ledger(book).earned_goals == 0 and book.stored.wood > timber and not ready(),"touch claims materials only")
	check(read(book.snapshot()) != null and not Orders.claim_goal(book,null),"durable single claim")
	panel.hide()
	await process_frame

func _jerky(world) -> void:
	var journal := book.settlement
	var definition := Orders.definition(11)
	# Supply and sell the scheduled meal, planks and blocks before the jerky.
	for i in 4:
		var amount := definition.portions(i)
		var kind: String = definition._data.demand_types[i]
		if kind in ["planks","blocks"]:
			supply(kind,amount)
			journal.hand_products[kind] -= amount
			journal.product_store[kind] += amount
		else:
			supply("meat",amount)
			book.carried.meat -= amount
			journal.cooked += amount
			journal.counter_stock += amount
		journal.market.order = Orders.prepare_trade(book,null,null,i,true)
		if i == 3: break
		check(Market.sell(journal,journal.served+1),"previous demand " + kind)
		Orders.finish_trade(book)
	var order: Dictionary = journal.market.order
	check(Orders.ledger(book).trade == "jerky" and read(book.snapshot()) != null,"saved jerky reservation")
	var counter = world.counter
	counter.set_active(false,journal.served)
	counter.set_active(true,journal.served)
	world.settlement_loop.conveyors.refresh_paths()
	counter._admit()
	counter.queue[0].body.position = counter.customer_point.position
	var feed = counter._serving_feed()
	if feed:
		for frame in 600:
			counter.show_goods(journal)
			feed.step(journal.market.sold.meal,journal.counter_stock,1.0/60.0,world.settlement_loop.conveyors.SPEED,true)
			if feed.ready(journal.market.sold.meal,order.goods.meal): break
		check(feed.ready(journal.market.sold.meal,order.goods.meal),"jerky reaches the serving board")
		if failed: return
	var before := int(journal.market.counter_cash)
	var portions := int(journal.counter_stock)
	counter._prepare_sale(order)
	if feed and feed.receiver:
		check(feed.runs.is_empty(), "no secondary serving track")
		for index in counter.sale_goods.size():
			var piece: Node3D = counter.meal_pile_piece(journal.market.sold.meal+index)
			check(piece.visible and piece.global_position.is_equal_approx(counter.sale_goods[index].source) and feed.receiver.inset(piece.global_position), "handoff starts at the occupied wide tray slot")
	counter._show_order(counter.queue[0].request,order)
	check(counter.queue[0].request.get_node("OrderBasket").text.ends_with("Jerky"),"customer asks for jerky")
	check(world.smokehouse.rack.visible and counter.meal.name == "Jerky","rack and jerky at counter")
	# Replay the compact service view under the objective and compass.
	world.actor.global_position = counter.service_point.global_position
	world.camera.global_position = world.actor.global_position + world.camera_follow_offset
	world.trial_camera.set_ratio(world.camera,1.45)
	world._refresh_hud_field(false)
	for frame in 80: world.follow_camera(1.0/60.0)
	await process_frame
	counter._show_order(counter.queue[0].request,order)
	var label: Label3D = counter.queue[0].request.get_node("OrderBasket")
	var camera: Camera3D = world.camera
	var center := camera.unproject_position(label.global_position)
	var scale_px := camera.unproject_position(label.global_position + camera.global_basis.x).distance_to(center)
	var size := ThemeDB.fallback_font.get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,label.font_size)
	size = (size + Vector2.ONE * 2 * label.outline_size) * label.pixel_size * scale_px
	var ticket := Rect2(center - size*0.5,size)
	check(root.get_visible_rect().encloses(ticket) and not ticket.intersects(world.opening_hud.objective.get_global_rect()),"full jerky label clears the objective at service")
	counter._clear_presentations()
	await process_frame
	check(journal.counter_stock == portions and journal.market.counter_cash == before,"no premature sale")
	counter._prepare_sale(order)
	counter._serve(counter.FOOD_TO_BOARD)
	check(journal.counter_stock == portions-order.goods.meal and journal.market.counter_cash == before+order.price,"one real sale")
	check(Orders.ledger(book).trade == "" and not world.smokehouse.rack.visible,"rack clears")
	check(not Market.sell(journal,order.id) and read(book.snapshot()) != null,"durable single jerky receipt")
