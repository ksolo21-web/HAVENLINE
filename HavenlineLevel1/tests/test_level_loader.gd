extends SceneTree
const Registry = preload("res://levels/level_registry.gd")
const Schema = preload("res://levels/level_schema.gd")
const DIRECTORY := "res://levels/data/"
var checks := 0
var failures := 0

func check(label: String, passed: bool) -> void:
	checks += 1
	if not passed:
		failures += 1
		push_error(label)

func _initialize() -> void:
	var started := Time.get_ticks_usec()
	var level := Registry.by_ordinal(1)
	var load_us := Time.get_ticks_usec() - started
	check("registered L1 loads",level != null)
	if level == null: quit(1); return
	check("registry caches identity",level == Registry.current({"level":1}))
	check("bounds and corrupt settlement",Registry.by_ordinal(0) == null and Registry.by_ordinal(Registry.WORLD_01.size()+1) == null and Registry.current({"level":1.5}) == null and Registry.current({}) == null)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIRECTORY + "w1_l01.json"))
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIRECTORY + "world1_l01_l10.json"))
	check("schema", Schema.validate(data).is_empty())
	# C1 98eb75e96 changed the shipping actor height after #134 froze this
	# reference. Confirm every other design field is still identical.
	var shipping: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://layout.json"))
	check("approved shipping actor and frozen reference heights",is_equal_approx(shipping.actor_height,1.90) and is_equal_approx(data.layout.actor_height,1.75))
	shipping.actor_height = data.layout.actor_height
	check("layout copied from shipping scene source",data.layout == shipping)
	check("integer, recursively immutable bills", level.offers().center_hearth.wood is int and level.offers().center_hearth.is_read_only())
	check("typed anchor", level.pad_anchors().watchtower is Vector2)
	for id: String in Registry.VEHICLE_BILLS:
		check("vehicle gate matches registry: " + id,
			level.unlock_level(id) == Registry.VEHICLE_UNLOCK_LEVEL
			and not Registry.offer_available(id, Registry.VEHICLE_UNLOCK_LEVEL - 1)
			and Registry.offer_available(id, Registry.VEHICLE_UNLOCK_LEVEL))
		check("vehicle bill matches registry: " + id, level.offers()[id] == Registry.VEHICLE_BILLS[id])
	check("state blocks", level.start_state() == data.start_state and level.end_state() == data.end_state and level.exit_conditions() == data.exit_requires)
	check("demand metadata",level.customer_demands() == 1 and level.order_sizes_frozen() == [1])
	check("raid and time metadata",level.raid() == data.raid and level.minutes() == data.minutes)
	var source_bills := {}
	for offer in data.offers: source_bills[offer.id] = offer.bill
	var matched := []
	var independent := []
	for item in plan.levels[0].items:
		if level.offers().has(item.id):
			check("plan L1 bill " + item.id,source_bills[item.id] == item.bill and item.bill.keys().all(func(kind): return level.offers()[item.id][kind] == item.bill[kind]))
			matched.append(item.id)
		else:
			independent.append(item.id)
	check("all nine matching L1 offers checked",matched.size() == 9)
	check("survivor uses a separate purchase ledger",independent == ["survivor_plot"] and plan.levels[0].items.back().bill.keys() == ["wood"] and plan.levels[0].items.back().bill.wood == 8)
	print("Level loader: %d/%d passed. Cold FileAccess, parse, validation and construction: %d us. Separate plan item: %s." % [checks-failures,checks,load_us,independent])
	quit(1 if failures else 0)
