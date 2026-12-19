extends Node3D
## The level catalogue owns mill slots. Work orders own all production and bills.
const Catalog = preload("res://field_camp_catalog.gd")

const SITES := {"woodshed":"process.feed_mill","woodshed_2":"process.sawmill"}
var sites := {}
var footprints := {}

func sync(inventory, processors) -> void:
	var plan := Catalog.plan(inventory.settlement.level)
	footprints.clear()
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

func occupied(point: Vector2, radius: float) -> bool:
	for footprint in footprints.values():
		if footprint.grow(radius).has_point(point): return true
	return false
