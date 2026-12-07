extends Node3D
## One catch at a time from the dock rack to its shore-wing crate.
const Kit := preload("res://field_station_kit.gd")
const Conveyors := preload("res://field_conveyors.gd")
const Catalog := preload("res://field_camp_catalog.gd")
const KEY := "shore_catch"
const CRATE_CAPACITY := 8
const REACH := 2.0

var world
var path := PackedVector3Array()
var length := 0.0
var rack_at := Vector3.INF
var crate_at := Vector3.INF
var cargo: Node3D
var stock: Node3D
var empty_crate: Node3D
var in_transit := false
var progress := 0.0
var ready_count := 0
var carried_count := 0
var landed_count := 0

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
	var rack := Catalog.point(Catalog.slot(plan, "shore.rack").xz)
	var crate := Catalog.point(Catalog.slot(plan, "shore.catch_crate").xz)
	rack_at = Vector3(rack.x, 0.0, rack.y)
	crate_at = Vector3(crate.x, 0.0, crate.y)
	cargo = Kit.instantiate("fish")
	add_child(cargo)
	stock = Kit.instantiate("fish_crate")
	add_child(stock)
	stock.position = crate_at
	_present()

func working() -> bool:
	return length > 0.0 and int(world.inventory.settlement.level) >= 11 and world.field_env.camp_layout_level >= 11

func can_cast() -> bool:
	return working() and world.settlement_loop.can_transact() and not world.showing_plot and not in_transit \
		and ready_count < CRATE_CAPACITY and _near(rack_at)

func can_unload() -> bool:
	return working() and world.settlement_loop.can_transact() and carried_count == 0 and ready_count > 0 and _near(crate_at)

func delivery_at() -> Vector3:
	return world.lakeshore.apron_position()

func can_deliver() -> bool:
	return working() and world.settlement_loop.can_transact() and carried_count > 0 and _near(delivery_at())

func _near(at: Vector3) -> bool:
	var player: Vector3 = world.actor.global_position
	return Vector2(player.x - at.x, player.z - at.z).length() <= REACH

func cast_line() -> bool:
	if not can_cast(): return false
	in_transit = true
	progress = 0.0
	_present()
	return world.settlement_loop.commit_receipt("shore_cast", rack_at)

func unload() -> bool:
	if not can_unload(): return false
	carried_count = ready_count
	ready_count = 0
	_present()
	return world.settlement_loop.commit_receipt("shore_catch_unloaded", crate_at)

func deliver() -> bool:
	if not can_deliver(): return false
	landed_count += carried_count
	carried_count = 0
	return world.settlement_loop.commit_receipt("shore_catch_delivered", delivery_at())

func advance(dt: float) -> void:
	if not in_transit or not working() or not world.settlement_loop.can_transact(): return
	progress = minf(1.0, progress + dt * Conveyors.SPEED / length)
	if progress < 1.0:
		_present()
		return
	in_transit = false
	progress = 0.0
	ready_count += 1
	_present()
	world.settlement_loop.commit_receipt("shore_catch_arrived", crate_at)

func _present() -> void:
	if not is_instance_valid(cargo): return
	cargo.visible = in_transit
	stock.visible = ready_count > 0
	if is_instance_valid(empty_crate): empty_crate.visible = ready_count == 0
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
	return {"in_transit": in_transit, "progress": progress, "ready": ready_count, "carried": carried_count, "landed": landed_count}

func restore(state: Variant) -> bool:
	if not state is Dictionary: return false
	if state.is_empty():
		in_transit = false
		progress = 0.0
		ready_count = 0
		carried_count = 0
		landed_count = 0
	else:
		if int(world.inventory.settlement.level) < 11 or not state.get("in_transit") is bool: return false
		var fraction: Variant = state.get("progress")
		var ready: Variant = state.get("ready")
		var carried: Variant = state.get("carried", 0)
		var landed: Variant = state.get("landed")
		if not _number(fraction) or fraction < 0.0 or fraction >= 1.0: return false
		if not _number(ready) or ready < 0 or ready > CRATE_CAPACITY or ready != int(ready): return false
		if not _number(carried) or carried < 0 or carried > CRATE_CAPACITY or carried != int(carried): return false
		if not _number(landed) or landed < 0 or landed >= 9007199254740000 or landed != int(landed): return false
		if (not state.in_transit and fraction > 0.0) or (state.in_transit and ready >= CRATE_CAPACITY): return false
		in_transit = state.in_transit
		progress = float(fraction)
		ready_count = int(ready)
		carried_count = int(carried)
		landed_count = int(landed)
	_present()
	return true

static func _number(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(float(value))
