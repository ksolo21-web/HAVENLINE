extends SceneTree

const Session := preload("res://tests/lifecycle_test_profile.gd")
const Catalog := preload("res://field_camp_catalog.gd")
const Layout := preload("res://field_camp_layout.gd")
const Reach := preload("res://field_reach.gd")
const TEST := "res://tests/qa_camp_payment_pad_clearance.gd"

var world
var failures: Array[String] = []
var checked := 0
var selected_conveyors := {}

func _initialize() -> void:
	if not Session.isolated(self, TEST): run.call_deferred()

func ground(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)

func footprint(mark: Node3D) -> Rect2:
	var result := Rect2()
	for name: String in ["Platform", "Brackets", "Gray"]:
		var mesh := mark.get_node_or_null(name) as MeshInstance3D
		if not mesh or not mesh.mesh: continue
		var box: AABB = mesh.global_transform * mesh.get_aabb()
		var rect := Rect2(ground(box.position), ground(box.size))
		result = result.merge(rect) if result.has_area() else rect
	return result

func gate_sweeps() -> Dictionary:
	var result := {}
	for gate in world.gates:
		if not gate.active: continue
		var margin: float = gate.SAFETY_MARGIN + gate.LEAF_DEPTH * 0.5
		var local := Vector2(gate.half_span + margin, gate.leaf_length + margin)
		var world_half := local if absf(gate.global_basis.z.z) > absf(gate.global_basis.z.x) else Vector2(local.y, local.x)
		result[gate.gate_id] = Rect2(ground(gate.global_position) - world_half, 2.0 * world_half)
	return result

func _inspect(label: String, mark: Node3D, floor: Rect2, reachable: Dictionary, sweeps: Dictionary) -> void:
	checked += 1
	var deck := footprint(mark)
	var clearance := deck.grow(Layout.CLEARANCE)
	if not deck.has_area() or not Catalog.fits_rect(world.field_env.camp_fence, clearance):
		failures.append(label + " crosses the palisade clearance")
	for id: String in sweeps:
		if clearance.intersects(sweeps[id]):
			failures.append(label + " touches the sweep of " + id)
	var standing := false
	var radius: float = world.layout.actor_radius
	for cell: Vector2i in reachable:
		var xz := floor.position + Vector2(cell) * Layout.VEHICLE_WALK_STEP
		if not deck.grow(Reach.NEAR + radius).has_point(xz): continue
		var feet := Vector3(xz.x, 0.0, xz.y)
		if Reach.payment_distance(mark, feet, radius) <= Reach.NEAR:
			standing = true
			break
	if not standing:
		failures.append(label + " has no connected standing position inside")

func run() -> void:
	world = load("res://field_opening.tscn").instantiate()
	root.add_child(world)
	world.set_physics_process(false)
	while not world.get_node("BootWarmup").finished:
		await process_frame
	var book = world.inventory
	for material: String in book.remaining("center_hearth"):
		var units: int = book.remaining("center_hearth")[material]
		for i in units:
			book.collect("pad-clearance-hearth-%d" % i, material)
		book.payment("center_hearth", material, false, units)
	world._finish_purchase("center_hearth")
	world.persist_requested = false
	for level in range(1, 11):
		if level > 1:
			var path := "res://tests/fixtures/w1_l%02d_start_v18.json" % level
			var snapshot = JSON.parse_string(FileAccess.get_file_as_string(path))
			if not book.restore(snapshot):
				failures.append("L%d earned fixture did not restore" % level)
				break
		world._apply_hearth(true, false)
		for purchased in [false, true]:
			var receipt: String = Catalog.PLOT_RECEIPTS.get(level, "")
			if purchased and not receipt.is_empty():
				book.paid[receipt] = book.costs[receipt].duplicate()
			world._sync_camp_plan(false)
			world._rebuild_campaign_pads()
			world._refresh_field()
			world.camp_layout.place_vehicle_offers()
			world.settlement_loop.works.refresh()
			var phase := "L%d extent %d" % [level, world.field_env.camp_layout_level]
			var floor: Rect2 = world.camp_layout.bounds().grow(-float(world.layout.actor_radius) - 0.18)
			var solids: Array[Rect2] = world.camp_layout.obstacles()
			var reachable: Dictionary = world.camp_layout._vehicle_walkable_floor(floor, solids)
			var sweeps := gate_sweeps()
			if level == 1 and not purchased and not world.settlement_loop.works.plot.visible:
				failures.append("the funded hearth shows the unpaid rescue pad")
			if level == 1:
				for entry in [[world.settlement_loop.works.plot, Vector2(-4.2,7.4)], [world.offer_floors[world.Progress.AXES], Vector2(-8.2,4.7)]]:
					var deck := footprint(entry[0])
					if not ground(entry[0].global_position).is_equal_approx(entry[1]) or not Rect2(-11,-11,22,22).encloses(deck.grow(1.5)):
						failures.append(phase + " incorrect square pad position or margin " + str(deck))
					print("SQUARE_PAD ",entry[0].name," ",deck)
				if not ground(world.depot.apron.global_position).is_equal_approx(Vector2(-6.6,-4.2)):
					failures.append("unload mat must be at (-6.6,-4.2)")
			_inspect(phase + " rescue", world.settlement_loop.works.plot, floor, reachable, sweeps)
			for mark: Node3D in [world.depot.apron, world.depot.upgrade_mark]:
				if mark.visible:
					_inspect(phase + " " + mark.name, mark, floor, reachable, sweeps)
			for id: String in world.offer_floors:
				var mark: Node3D = world.offer_floors[id]
				if mark.visible and not book.complete(id):
					_inspect(phase + " " + id, mark, floor, reachable, sweeps)
			for id: String in world.Progress.LINES:
				if not book.offer_open(id): continue
				var menu = world.settlement_loop.conveyors.menu
				menu.select(id)
				var line: Node3D = world.offer_floors[id]
				selected_conveyors[phase + " " + id] = [line.position.x, line.position.z]
				_inspect(phase + " selected " + id, line, floor, reachable, sweeps)
				menu.select(id)
			await process_frame
	print("CAMP_PAYMENT_PAD_CLEARANCE ", JSON.stringify({"checked": checked, "selected_conveyors": selected_conveyors, "failures": failures}))
	await Session.drain_field_audio(self, world)
	world.queue_free()
	await process_frame
	quit(int(not failures.is_empty()))
