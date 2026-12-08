extends Node3D
## The shore crate feeds the remote west inlet of the camp cooker.
const Kit := preload("res://field_station_kit.gd")
const Conveyors := preload("res://field_conveyors.gd")
const Cook := preload("res://field_settlement.gd")
const Catalog := preload("res://field_camp_catalog.gd")
const KEY := "shore_catch"
const CRATE_CAPACITY := 8
const REACH := 2.0

var world
var path := PackedVector3Array()
var length := 0.0
var rack_at := Vector3.INF
var crate_at := Vector3.INF
var inlet_at := Vector3.INF
var cargo: Node3D
var hand: Node3D
var stock: Node3D
var inlet_stock: Node3D
var empty_crate: Node3D
var empty_inlet: Node3D
var in_transit := false
var progress := 0.0
var ready_count := 0
var carried_count := 0
var landed_count := 0
var raw_inlet := 0
var cook_seconds := 0.0

func install(host) -> void:
	world = host
	name = "ShoreCatch"

func build(plan: Dictionary) -> void:
	path.clear()
	length = 0.0
	for site: Array in plan.spine.catch:
		path.append(Vector3(site[0], 0.49, site[1]))
	for i in range(1, path.size()):
		length += path[i - 1].distance_to(path[i])
	rack_at = _site(plan, "shore.rack")
	crate_at = _site(plan, "shore.catch_crate")
	inlet_at = _site(plan, "shore.cooker_inlet")
	cargo = Kit.instantiate("fish")
	add_child(cargo)
	hand = Kit.instantiate("fish")
	world.actor.add_child(hand)
	hand.position = Vector3(0.0, 1.12, -0.48)
	stock = Kit.instantiate("fish_crate")
	add_child(stock)
	stock.position = crate_at
	inlet_stock = Kit.instantiate("fish_crate")
	add_child(inlet_stock)
	inlet_stock.position = inlet_at
	_present()

func _site(plan: Dictionary, id: String) -> Vector3:
	var at := Catalog.point(Catalog.slot(plan, id).xz)
	return Vector3(at.x, 0.0, at.y)

func working() -> bool:
	return length > 0.0 and int(world.inventory.settlement.level) >= 11 and world.field_env.camp_layout_level >= 11

func can_cast() -> bool:
	return (working() and world.settlement_loop.can_transact() and not world.showing_plot
		and carried_count == 0 and ready_count < CRATE_CAPACITY and _near(rack_at))

func can_unload() -> bool:
	return (working() and world.settlement_loop.can_transact() and not world.showing_plot
		and carried_count > 0 and ready_count < CRATE_CAPACITY and _near(crate_at))

func _near(at: Vector3) -> bool:
	var player: Vector3 = world.actor.global_position
	return Vector2(player.x - at.x, player.z - at.z).length() <= REACH

func cast_line() -> bool:
	if not can_cast(): return false
	carried_count += 1
	_present()
	return world.settlement_loop.commit_receipt("shore_cast", rack_at, "pickup_full")

func unload() -> bool:
	if not can_unload(): return false
	var amount := mini(carried_count, CRATE_CAPACITY - ready_count)
	carried_count -= amount
	ready_count += amount
	_present()
	return world.settlement_loop.commit_receipt("shore_catch_unloaded", crate_at, "deposit_meat")

func advance(dt: float) -> void:
	var loop = world.settlement_loop
	if not working() or not loop.can_transact() or not loop._producer_usable("meat"): return
	if not in_transit:
		if ready_count == 0 or raw_inlet >= Cook.HOPPER_CAPACITY: return
		ready_count -= 1
		in_transit = true
		_present()
		loop.commit_receipt("conveyor_dispatch", path[0], "carry")
		return
	progress = minf(1.0, progress + dt * Conveyors.SPEED / length)
	if progress < 1.0:
		_present()
		return
	in_transit = false
	progress = 0.0
	raw_inlet += 1
	landed_count += 1
	_present()
	loop.commit_receipt("shore_catch_delivered", inlet_at, "deposit_meat")

func recipe_can_run() -> bool:
	var journal: Dictionary = world.inventory.settlement
	return (working() and raw_inlet > 0 and world.settlement_loop._producer_usable("meat")
		and journal.work_seconds.meat == 0.0 and Cook.waiting_meals(journal) < Cook.ROAST_RACK_CAPACITY)

func advance_recipe(dt: float) -> bool:
	if cook_seconds == 0.0: world._event("cooker_start", inlet_at)
	cook_seconds = minf(Cook.CYCLE_SECONDS.meat, cook_seconds + dt)
	if cook_seconds + 0.000001 < Cook.CYCLE_SECONDS.meat: return true
	cook_seconds = 0.0
	raw_inlet -= 1
	var journal: Dictionary = world.inventory.settlement
	journal.cooked += 1
	Cook.fish_meals(journal).ready += 1
	_present()
	return world.settlement_loop.commit_receipt("meal_ready", world.lakeshore.cooker_output.global_position)

func _present() -> void:
	if not is_instance_valid(cargo): return
	cargo.visible = in_transit
	stock.visible = ready_count > 0
	inlet_stock.visible = raw_inlet > 0
	hand.visible = carried_count > 0
	if is_instance_valid(empty_crate): empty_crate.visible = ready_count == 0
	if is_instance_valid(empty_inlet): empty_inlet.visible = raw_inlet == 0
	if not in_transit: return
	var distance := progress * length
	for i in range(1, path.size()):
		var span := path[i - 1].distance_to(path[i])
		if span <= 0.0: continue
		if distance <= span or i == path.size() - 1:
			cargo.position = path[i - 1].lerp(path[i], clampf(distance / span, 0.0, 1.0))
			var direction := path[i] - path[i - 1]
			cargo.rotation.y = atan2(direction.x, direction.z)
			return
		distance -= span

func snapshot() -> Dictionary:
	if not in_transit and ready_count == 0 and carried_count == 0 and landed_count == 0: return {}
	return {"in_transit": in_transit, "progress": progress, "ready": ready_count,
		"carried": carried_count, "landed": landed_count, "raw_inlet": raw_inlet, "cook_seconds": cook_seconds}

func restore(state: Variant) -> bool:
	if not state is Dictionary: return false
	if state.is_empty():
		if world.inventory.settlement.has(Cook.FISH_MEAL): return false
		in_transit = false
		progress = 0.0
		ready_count = 0
		carried_count = 0
		landed_count = 0
		raw_inlet = 0
		cook_seconds = 0.0
	else:
		var journal: Dictionary = world.inventory.settlement
		if int(journal.level) < 11 or not state.get("in_transit") is bool: return false
		var fraction: Variant = state.get("progress")
		var ready: Variant = state.get("ready")
		var carried: Variant = state.get("carried", 0)
		var landed: Variant = state.get("landed")
		var raw: Variant = state.get("raw_inlet", 0)
		var elapsed: Variant = state.get("cook_seconds", 0.0)
		if not _number(fraction) or fraction < 0.0 or fraction >= 1.0: return false
		if not _count(ready, CRATE_CAPACITY) or not _count(carried, CRATE_CAPACITY): return false
		if not _count(landed, 9007199254740000) or not _count(raw, Cook.HOPPER_CAPACITY) or raw > landed: return false
		if not _number(elapsed) or elapsed < 0.0 or elapsed >= Cook.CYCLE_SECONDS.meat: return false
		if elapsed > 0.0 and (raw == 0 or journal.work_seconds.meat > 0.0): return false
		if Cook.cooked_fish_meals(journal) > landed - raw:
			return false
		if state.in_transit and state.has("raw_inlet") and raw >= Cook.HOPPER_CAPACITY: return false
		if not state.in_transit and fraction > 0.0: return false
		if state.in_transit and not state.has("raw_inlet") and ready >= CRATE_CAPACITY: return false
		# Prior drafts used this slot on the rack-to-crate track. Land that
		# single paid-for trip at its crate before switching track direction.
		var legacy_catch: bool = state.in_transit and not state.has("raw_inlet")
		in_transit = state.in_transit and not legacy_catch
		progress = float(fraction) if in_transit else 0.0
		ready_count = int(ready) + int(legacy_catch)
		carried_count = int(carried)
		landed_count = int(landed)
		raw_inlet = int(raw)
		cook_seconds = float(elapsed)
	_present()
	return true

static func _number(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(float(value))

static func _count(value: Variant, maximum: int) -> bool:
	return _number(value) and value >= 0 and value <= maximum and value == int(value)
