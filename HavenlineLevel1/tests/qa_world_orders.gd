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
		if id in Orders.NATIVE:
			native(id)
			continue
		check(Orders.current(level,state).get("id") == id,"published order " + id)
		if failed: return
		if id == "smokehouse_step1":
			supply("wood",1)
			check(Orders.fund(book,null,id) and not book.work_owned("smokehouse"),"partial tender")
			reload_book()
			state = Orders.ledger(book)
			check(state.partial.wood > 0,"saved payment")
			var invalid := book.snapshot()
			invalid.world[Orders.KEY].partial.wood += 1
			check(read(invalid)==null,"cannot mint work")
		var cost := Orders.due(level,state)
		for kind in cost: supply(kind,cost[kind])
		check(Orders.fund(book,null,id),"complete " + id)
		check(book.work_owned(definition.purchase_key(id)) and not Orders.fund(book,null,id),"one receipt per item")
		if failed: return
	check(not ready(),"orders remain")
	var supplied := 0
	var journal := book.settlement
	for i in definition.delivery_count():
		var count := definition.portions(i)
		supplied += count
		check(count > 0 and count <= Settlement.COUNTER_RACK_CAPACITY,"rack capacity")
		supply("meat",count)
		book.carried.meat -= count
		journal.cooked += count
		journal.counter_stock += count
		var id := int(journal.served)+1
		journal.market.order = Market.new_order(id,count)
		check(Market.sell(journal,id),"paid delivery")
		check(ready() == (i+1 == definition.delivery_count()),"exit only on last sale")
	check(supplied == definition.order_sizes_frozen().reduce(func(a,b):return a+b,0),"all goods accounted for")
	if level in [11,12,14,21,27,31,41,50]:
		reload_book()
		check(ready(),"exit survives restart")
	print("WORLD_ORDERS L%d work=%d orders=%d goods=%d" % [level,definition.offers().size(),definition.customer_demands(),supplied])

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
		Orders.ledger(book).finished = true
		reload_book()
		check(book.works_finished() and not ready() and Levels.by_ordinal(51) == null,"one final milestone")
	print("WORLD_ORDERS checks=",checks," failed=",failed)
	quit(int(failed))
