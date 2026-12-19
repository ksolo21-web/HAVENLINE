extends SceneTree
## Supply resources deterministically. Exercise the shipping inventory, recipes,
## counter sale, tender, v18 conservation checks and level exits, without billing.
const Orders = preload("res://levels/world_orders.gd")
const Levels = preload("res://levels/level_registry.gd")
const Inventory = preload("res://field_inventory.gd")
const Settlement = preload("res://field_settlement.gd")
const Market = preload("res://field_market.gd")
const Pressure = preload("res://field_camp_pressure.gd")
var book: Inventory
var serial := 0
var checks := 0
var seen := {}
var failed := false

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok and not failed:
		push_error("L%d · %s" % [book.settlement.level,label])
		failed = true

func read(state: Dictionary) -> Inventory:
	var next := Inventory.new()
	if not next.configure(Levels.campaign_offers()) or not next.restore(state): return null
	return next

func reload_book() -> void:
	var saved: Dictionary = JSON.parse_string(JSON.stringify(book.snapshot()))
	var copy := read(saved)
	check(copy != null,"balanced v18 save restores")
	if copy: book = copy

func supply(kind: String, amount: int) -> void:
	if amount <= 0: return
	if kind in Orders.RECIPES:
		var inputs := Orders.ingredients(kind)
		for input in inputs: supply(input,int(inputs[input])*amount)
		if Orders.ledger(book).recipe != kind: check(Orders.select(book,kind),"unlock " + kind)
		for i in amount:
			var seconds: float = {"rubber":3.0,"steel":4.0,"frame":6.0}[kind]
			check(not Orders.produce(book,null,seconds-0.25) and Orders.produce(book,null,0.25),"timed " + kind)
		return
	for i in amount:
		serial += 1
		var token := "issued-%d" % serial
		if kind in Settlement.HAND_PRODUCTS:
			var raw: String = book.Kinds.INPUT_FOR[kind]
			assert(book.collect(token,raw))
			book.carried[raw] -= 1
			book.settlement["processed_" + raw] += 1
			book.settlement.hand_products[kind] += 1
		elif kind == "fuel":
			assert(book.collect(token,"crude_oil"))
			book.carried.crude_oil -= 1
			book.settlement.refinery.batches += 1
			book.collected[Settlement.REFINERY_TOKEN + str(book.settlement.refinery.batches)] = "fuel"
			book.carried.fuel += 1
		else:
			assert(book.collect(token,kind))

func native(id: String) -> void:
	for kind in book.remaining(id):
		var quantity := int(book.remaining(id)[kind])
		if quantity == 0: continue
		supply(kind,quantity)
		check(book.payment(id,kind,kind == "rubber",quantity),"native payment " + id + "/" + kind)
	check(book.complete(id),"native receipt " + id)

func ready() -> bool:
	return Settlement.current_exit_met(book.settlement,book.build_order,book.world_state)

func run_level(level: int) -> void:
	book.settlement.level = level
	book.settlement.campaign.start_served = book.settlement.served
	var definition := Levels.by_ordinal(level)
	var state := Orders.ledger(book)
	check(not ready(),"cannot skip work")
	for id in definition.exit_conditions().paid:
		if level == 11 and id == "L11_project_1":
			var earned := int(state.earned_goals)
			check(earned > 0 and Orders.claim_goal(book,null) and state.earned_goals == earned-1, "daily materials claimed")
			check(not Orders.claim_goal(book,null) and not book.work_owned(id), "cannot double claim or skip payment")
		if id in Orders.NATIVE:
			native(id)
			continue
		check(Orders.current(level,state).get("id") == id,"published order " + id)
		if failed: return
		if id == "smokehouse_step1":
			if state.partial.is_empty():
				supply("wood",1)
				check(Orders.fund(book,null,id),"partial tender")
			check(not book.work_owned("smokehouse"),"partial tender does not unlock station")
			reload_book()
			state = Orders.ledger(book)
			check(state.partial.wood > 0,"saved payment")
			var invalid := book.snapshot()
			invalid.world[Orders.KEY].partial.wood -= 1
			check(read(invalid)==null,"cannot mint work")
		var cost := Orders.due(level,state)
		for kind in cost: supply(kind,cost[kind])
		check(Orders.fund(book,null,id),"complete " + id)
		check(book.work_owned(definition.purchase_key(id)) and not Orders.fund(book,null,id),"one receipt per item")
		if failed: return
	check(not ready(),"orders remain")
	verify_economy(level)
	if failed: return
	var supplied := 0
	var journal := book.settlement
	for i in definition.delivery_count():
		var count := definition.portions(i)
		supplied += count
		check(count > 0 and count <= Settlement.COUNTER_RACK_CAPACITY,"rack capacity")
		var choices: Array = definition._data.demand_types
		var wanted: String = choices[i % choices.size()]
		if wanted in Orders.TRADE_PRODUCTS:
			var kind: String = Orders.TRADE_PRODUCTS[wanted]
			supply(kind,count*2)
			journal.hand_products[kind] -= count*2
			journal.product_store[kind] += count*2
		var trips := 0
		while Orders.deliveries(journal,book.world_state) == i and trips < 2:
			var id := int(journal.served)+1
			journal.market.order = Orders.prepare_trade(book,null,null,i,true)
			var label: String = Orders.ledger(book).trade
			seen[label] = true
			if label in ["","jerky"]:
				supply("meat",count)
				book.carried.meat -= count
				journal.cooked += count
				journal.counter_stock += count
			elif level == 11 and i == 1:
				check(read(book.snapshot()) != null,"reserved order survives reload")
			check(Market.sell(journal,id),"paid delivery")
			Orders.finish_trade(book)
			trips += 1
			if Orders.deliveries(journal,book.world_state) == i:
				check(not ready() and journal.campaign.next_order_in == 0,"extra goods are still due")
		check(Orders.deliveries(journal,book.world_state) == i+1,"one ordered batch")
		check(ready() == (i+1 == definition.delivery_count()),"exit only on last sale")
	check(supplied == definition.order_sizes_frozen().reduce(func(a,b):return a+b,0),"all goods accounted for")
	if level in [11,12,14,21,27,31,41,50]:
		reload_book()
		check(ready(),"exit survives restart")
	print("WORLD_ORDERS L%d work=%d orders=%d goods=%d" % [level,definition.offers().size(),definition.customer_demands(),supplied])

func verify_economy(level: int) -> void:
	var state := Orders.ledger(book)
	check(Orders.recruits(state)+2 == int(Levels.by_ordinal(level).end_state().survivors),"earned crew only")
	if level == 11:
		var daily := Orders.initial(11)
		Orders.roll_day(daily,86400*10)
		check(daily.goals == {"work":1,"order":1,"raid":1},"three goals")
		Orders.roll_day(daily,86400*8)
		check(daily.day == 10 and daily.goals.order == 1,"clock rollback")
		Orders.roll_day(daily,86400*20)
		check(daily.goals == {"work":3,"order":3,"raid":3},"three-day bank")
	if level in [11,21,32]:
		var before := int(book.stored.wood)
		var receipts := book.collected.size()
		var rate := float(Orders.rates(book).wood)
		var hours := 8 if level == 11 else 12
		var expected := floori(rate*hours*30 + float(state.yield_fraction.get("wood",0)))
		check(not Orders.station_output(book,-1,true),"negative time produces nothing")
		check(Orders.station_output(book,86400,true) and book.stored.wood == before+expected,"offline station cap")
		check(book.collected.size() == receipts and state.issued.size() <= 7,"away output has bounded receipts")
		if level == 11:
			var wrong := book.snapshot()
			wrong.world[Orders.KEY].issued.wood += 1
			check(read(wrong) == null,"unbalanced station receipt rejected")
	var pressure := Pressure.new()
	var row := pressure.pacing_row(level)
	check(row.max_alive >= 4 and row.max_alive <= 8 and row.interval_s >= 45,"pressure bounds")
	var sites := [{"id":"gate-south","position":Vector3.ZERO,"normal":Vector2.DOWN,"side":"south"}]
	var spawned := false
	for tick in 600:
		var step := pressure.advance(.25,level,5,sites,[],func(_at,_target):return true,{"total":0})
		if not step.spawn.is_empty():
			spawned = true
			break
	check(spawned,"active raid after L10")
	if level == 50:
		var gate := preload("res://field_raid_director.gd").new()
		gate.set_level(50)
		gate.damage("gate-south",5,true)
		var restored := preload("res://field_raid_director.gd").new()
		restored.set_level(50)
		check(restored.restore(gate.snapshot()) and restored.hp("gate-south")==103,"L50 damaged gate survives restart")
	if level == 27:
		check(book.mission_book().state.discoveries.has("rubber"),"first crafted rubber discovers it")
	if level == 50:
		for station in book.Missions.catalog.guide_stations:
			if station in ["quarry_drill","watchtower","meal_conveyor","supply_conveyors"]: continue
			check(book.mission_book().state.discoveries.has(station),"discovered station " + station)
	if level in [28,33]:
		var amount := 0
		for count in 100: amount += Orders.truck_yield(book,"slate",1)
		check(amount == (108 if level == 28 else 150),"truck ramp")

func _initialize() -> void:
	book = read(JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/w1_l10_start_v18.json")))
	if not book:
		push_error("L10 fixture failed to restore")
		quit(1)
		return
	for id in Levels.by_ordinal(10).exit_conditions().paid:
		if not book.complete(id): native(id)
	for level in range(11,51):
		run_level(level)
		if failed: break
	if not failed:
		check(seen.has_all(["","planks","blocks","jerky","caravan","contract"]),"all eligible demand types")
		Orders.ledger(book).finished = true
		reload_book()
		check(book.works_finished() and not ready() and Levels.by_ordinal(51) == null,"one final milestone")
	print("WORLD_ORDERS checks=",checks," failed=",failed)
	quit(int(failed))
