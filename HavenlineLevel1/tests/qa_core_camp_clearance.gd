extends "res://tests/qa_camp_payment_pad_clearance.gd"

const CLEARANCE_TEST := "res://tests/qa_core_camp_clearance.gd"
const Receiver := preload("res://field_conveyor_receiver.gd")

func _initialize() -> void:
	if not Session.isolated(self, CLEARANCE_TEST): run.call_deferred()

func _region(rows: Array[Dictionary], name: String, owner: String, rect: Rect2) -> void:
	if rect.has_area(): rows.append({"name": name, "owner": owner, "rect": rect})

func _regions() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var layout = world.camp_layout
	for id: String in Layout.NAMES:
		if not layout.owned(id): continue
		var at: Vector2 = layout.center(id)
		_region(rows, id, id, layout.placement_footprint(id, at))
		var index := 0
		for service: Rect2 in layout.service_areas(id, at):
			index += 1
			_region(rows, "%s approach %d" % [id, index], id, service)
	for mark: Node3D in [world.depot.apron, world.depot.upgrade_mark]:
		if mark.visible: _region(rows, mark.name, "storage_wood", footprint(mark))
	if world.settlement_loop.works.plot.visible:
		_region(rows, "rescue tender", "rescue", footprint(world.settlement_loop.works.plot))
	for id: String in world.offer_floors:
		var mark: Node3D = world.offer_floors[id]
		if mark.visible and not world.inventory.complete(id):
			_region(rows, id, id, footprint(mark))
	var sweeps := gate_sweeps()
	for id: String in sweeps:
		_region(rows, id, id, sweeps[id])
	var receiver := Receiver.new()
	if world.inventory.complete("meal_conveyor") and receiver.position_for(world, Vector3.RIGHT):
		# The counter and the paid receiver form one serving station. The
		# receiver is an alternative pickup side of that very counter.
		_region(rows, "attached meal receiver", "north_counter", receiver.shell)
	return rows

func _clearance(a: Rect2, b: Rect2) -> float:
	var x := maxf(a.position.x - b.end.x, b.position.x - a.end.x)
	var z := maxf(a.position.y - b.end.y, b.position.y - a.end.y)
	if x < 0.0 and z < 0.0: return maxf(x, z)
	return Vector2(maxf(0.0, x), maxf(0.0, z)).length()

func _measure(a: Dictionary, b: Dictionary) -> float:
	if b.name == "center_hearth": return _measure(b, a)
	if a.name == "center_hearth":
		var circle: Rect2 = a.rect
		var other: Rect2 = b.rect
		var center := circle.get_center()
		return center.distance_to(center.clamp(other.position, other.end)) - circle.size.x * 0.5
	return _clearance(a.rect, b.rect)

func run() -> void:
	world = load("res://field_opening.tscn").instantiate()
	root.add_child(world)
	world.set_physics_process(false)
	while not world.get_node("BootWarmup").finished:
		await process_frame
	world.persist_requested = false
	var book = world.inventory
	var worst := {}
	for level in range(1, 11):
		if level > 1:
			var snapshot = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/w1_l%02d_start_v18.json" % level))
			if not book.restore(snapshot):
				failures.append("L%d earned fixture did not restore" % level)
				break
		world._apply_hearth(true, false)
		for id: String in book.costs:
			if world.Progress.Levels.offer_available(id, level):
				book.paid[id] = book.costs[id].duplicate()
		world._sync_camp_plan(false)
		world._rebuild_campaign_pads()
		world._refresh_field()
		world.settlement_loop.works.refresh()
		var label := "L%d" % level
		var rows := _regions()
		var min_clearance := INF
		for i in rows.size():
			for j in range(i + 1, rows.size()):
				# A station's own receiver and service area share its module.
				if rows[i].owner == rows[j].owner: continue
				var distance := _measure(rows[i], rows[j])
				min_clearance = minf(distance, min_clearance)
				checked += 1
				if distance < Layout.CLEARANCE:
					failures.append("%s: %s / %s %.3f m" % [label, rows[i].name, rows[j].name, distance])
		worst[label] = snappedf(min_clearance, 0.001)
		await process_frame
	print("CORE_CAMP_CLEARANCE ", JSON.stringify({"pairs": checked, "worst_m": worst, "failures": failures}))
	await Session.drain_field_audio(self, world)
	world.queue_free()
	await process_frame
	quit(int(not failures.is_empty()))
