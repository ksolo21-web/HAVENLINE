extends Node3D
## The level catalogue owns mill slots. Work orders own all production and bills.
const Catalog = preload("res://field_camp_catalog.gd")

const SITES := {"woodshed":"process.feed_mill","woodshed_2":"process.sawmill"}
var sites := {}
var footprints := {}
var north: Node3D

func sync(inventory, processors) -> void:
	var plan := Catalog.plan(inventory.settlement.level)
	footprints.clear()
	_sync_counter(plan,inventory,processors.world.counter)
	for id in SITES:
		var site := Catalog.slot(plan,SITES[id])
		if site.is_empty() or not inventory.work_owned(id):
			if sites.has(id):
				remove_child(sites[id])
				sites[id].queue_free()
				sites.erase(id)
			continue
		var center := Catalog.point(site.xz)
		if not sites.has(id):
			var machine: Node3D = processors.MACHINES.wood.instantiate()
			machine.name = site.form
			add_child(machine)
			sites[id] = machine
			var wheel := machine.find_child("SawRotor",true,false)
			if wheel:
				var turn := wheel.create_tween().set_loops()
				turn.tween_property(wheel,"rotation:z",TAU,TAU/7.4).from(0.0)
		sites[id].position = Vector3(center.x,0.025,center.y)
		var bounds: Rect2 = processors.FOOTPRINT.wood
		footprints[id] = Rect2(center+bounds.position,bounds.size)

# The L14 purchase already controls order cadence. The second physical
# hatch appears only on plans with a service.counter_n site (L20 onward).
# Its worker side faces south. Both desks use the sole market and till.
func _sync_counter(plan: Dictionary, inventory, counter) -> void:
	var slot := Catalog.slot(plan,"service.counter_n")
	if slot.is_empty() or not inventory.work_owned("customer_lane_2"):
		if north:
			remove_child(north)
			north.queue_free()
			north = null
		return
	if not north:
		north = counter.COUNTER.instantiate()
		north.name = "NorthService"
		north.rotation.y = -PI/2.0
		add_child(north)
	var center := Catalog.point(slot.xz)
	var size := Catalog.point(slot.size)
	north.position = Vector3(center.x,0,center.y)
	footprints[slot.id] = Rect2(center-size*.5,size)

func north_service(at: Vector3, counter) -> bool:
	if not north or not counter.active: return false
	var local := north.to_local(at)
	# The authored service marker sits past the end post. Reuse the
	# rounded service area instead of treating the timber as the reach.
	return local.x >= counter.HALF_BAY and counter.at_service(counter.to_global(local))

func occupied(point: Vector2, radius: float) -> bool:
	for footprint in footprints.values():
		if footprint.grow(radius).has_point(point): return true
	return false
