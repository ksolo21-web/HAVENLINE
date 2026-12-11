extends SceneTree

const Session := preload("res://tests/lifecycle_test_profile.gd")
const TEST := "res://tests/qa_stock_label_anchors.gd"
const SCREENS := [Vector2i(1080, 2520), Vector2i(1968, 2184), Vector2i(1080, 2520), Vector2i(948, 1048)]

var world
var failures := PackedStringArray()
var minimum_visible := 100
var queue_witnesses := 0
var comparison_stage := ""

func _initialize() -> void:
	if not Session.isolated(self, TEST): run.call_deferred()

func _project(label: Label3D) -> Rect2:
	var font := label.font if label.font != null else ThemeDB.fallback_font
	var size := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size)
	var half := (size + Vector2.ONE * label.outline_size * 2.0) * label.pixel_size * 0.5
	var low := Vector2.INF
	var high := -Vector2.INF
	for x: float in [-half.x, half.x]:
		for y: float in [-half.y, half.y]:
			var pixel: Vector2 = world.camera.unproject_position(label.to_global(Vector3(x, y, 0.0)))
			low = low.min(pixel)
			high = high.max(pixel)
	return Rect2(low, high - low)

func _project_world_box(bounds: AABB) -> Rect2:
	var first: Vector2 = world.camera.unproject_position(bounds.position)
	var result := Rect2(first, Vector2.ZERO)
	for i in 8: result = result.expand(world.camera.unproject_position(bounds.get_endpoint(i)))
	return result

func mesh_hull(mesh: MeshInstance3D) -> PackedVector2Array:
	var projected := PackedVector2Array()
	for vertex: Vector3 in mesh.mesh.get_faces():
		projected.append(world.camera.unproject_position(mesh.to_global(vertex)))
	return Geometry2D.convex_hull(projected)

func intersects_draw(rect: Rect2, shape: Variant) -> bool:
	if shape is Rect2:
		return rect.intersects(shape)
	var points := PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
	return not Geometry2D.intersect_polygons(points, shape).is_empty()

func _other_draws() -> Dictionary:
	var result := {}
	var counter = world.counter
	for entries: Array in [counter.queue, counter.leaving]:
		for visitor: Dictionary in entries:
			var body: Node3D = visitor.body
			var at := body.global_position
			result[body.name] = _project_world_box(AABB(at - Vector3(0.22, 0.0, 0.22), Vector3(0.44, 1.90, 0.44)))
			var request: Node3D = visitor.request
			for part in request.get_children():
				if not part.is_visible_in_tree(): continue
				var pixel: Vector2 = world.camera.unproject_position(part.global_position)
				var width := 0.0
				var height := 0.0
				if part is Sprite3D:
					var art: Vector2 = part.texture.get_size() * part.pixel_size
					width = art.x
					height = art.y + absf(part.offset.y) * part.pixel_size * 2.0
				elif part is Label3D:
					var font: Font = part.font if part.font else ThemeDB.fallback_font
					var text: Vector2 = font.get_string_size(part.text, HORIZONTAL_ALIGNMENT_LEFT, -1, part.font_size)
					width = (text.x + part.outline_size * 2.0) * part.pixel_size
					height = (text.y + part.outline_size * 2.0) * part.pixel_size
				var scale: float = world.camera.unproject_position(part.global_position + world.camera.global_basis.x).distance_to(pixel)
				var size := Vector2(width, height) * scale
				result["%s %s" % [body.name, part.name]] = Rect2(pixel - size * 0.5, size)
	for header: Label3D in world.depot.house.shelves:
		if header.is_visible_in_tree(): result[header.name] = _project(header)
	var props: Array[Node3D] = [counter.hatch_shelf, world.depot.apron, world.depot.upgrade_mark]
	for id: String in world.offer_floors:
		if not world.inventory.complete(id): props.append(world.offer_floors[id])
	for prop: Node3D in props:
		if not is_instance_valid(prop) or not prop.is_visible_in_tree(): continue
		for mesh: MeshInstance3D in prop.find_children("*", "MeshInstance3D", true, false):
			if mesh.is_visible_in_tree():
				result["%s/%s" % [prop.name, mesh.name]] = mesh_hull(mesh)
	return result

func _verify_screen(level: int, size: Vector2i) -> void:
	root.size = size
	await process_frame
	world.opening_hud.reflow()
	var label_rects := {}
	for kind: String in world.depot.labels:
		var label: Label3D = world.depot.labels[kind]
		if not label.is_visible_in_tree(): continue
		label_rects[kind] = _project(label)
	minimum_visible = mini(minimum_visible, label_rects.size())
	var obstructions := _other_draws()
	if not world.counter.queue.is_empty() or not world.counter.leaving.is_empty(): queue_witnesses += 1

	for first: String in label_rects:
		for second: String in label_rects:
			if first >= second: continue
			if label_rects[first].intersects(label_rects[second]):
				failures.append("L%d %s %s overlaps %s" % [level, size, first, second])
		for name in obstructions:
			if intersects_draw(label_rects[first], obstructions[name]):
				failures.append("L%d %s %s %s overlaps %s" % [level, size, comparison_stage, first, name])
		if label_rects[first].intersects(world.opening_hud.counts_area):
			failures.append("L%d %s %s overlaps the resource bar" % [level, size, first])
		var objective: Control = world.opening_hud.objective
		if objective.is_visible_in_tree() and label_rects[first].intersects(objective.get_global_rect()):
			failures.append("L%d %s %s overlaps the objective" % [level, size, first])

func mount_depth(label: Label3D, face: MeshInstance3D) -> float:
	var origin := face.to_local(label.global_position)
	var outward := (face.global_basis.inverse() * label.global_basis.z).normalized()
	var triangles := face.mesh.get_faces()
	var distance := INF
	for index in range(0, triangles.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(origin, -outward,
			triangles[index], triangles[index + 1], triangles[index + 2])
		if hit is Vector3: distance = minf(distance, origin.distance_to(hit))
	return distance

func run() -> void:
	world = load("res://field_opening.tscn").instantiate()
	root.add_child(world)
	world.set_physics_process(false)
	while not world.get_node("BootWarmup").finished: await process_frame
	world.persist_requested = false
	var book = world.inventory
	for id: String in ["center_hearth", "expansion_1", "storage_wood", "storage_stone", "storage_meat", "expansion_2"]:
		book.paid[id] = book.costs[id].duplicate()
	for level in [1, 10]:
		if level == 10:
			var data = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/w1_l10_start_v18.json"))
			if not book.restore(data):
				failures.append("Earned L10 did not restore")
				break
			book.paid.L10_project_2 = book.costs.L10_project_2.duplicate()
		world._apply_hearth(true, false)
		world._sync_camp_plan(false)
		var house: Node3D = world.depot.house
		world.actor.global_position = house.to_global(Vector3(0.0, 0.0, 0.2))
		for kind in ["wood", "stone", "meat"]: book.stored[kind] = 103
		world.depot.refresh(true)
		house.inside_view = true
		world.depot._update_interior()
		var positions := {}
		for kind: String in world.depot.labels:
			var label: Label3D = world.depot.labels[kind]
			var face: Vector3 = house.bay_label_position(kind)
			var t2: bool = is_instance_valid(house.tier_two) and house.tier_two.visible
			var surface_normal := Vector3.UP
			if not t2:
				surface_normal = {"meat": Vector3.BACK, "coal": Vector3.RIGHT,
					"slate": Vector3.RIGHT, "metal": Vector3.RIGHT, "fuel": Vector3.RIGHT}.get(kind, Vector3.UP)
			if not house.is_ancestor_of(label) or label.global_position.distance_to(face) > 0.01 \
					or not label.global_basis.z.normalized().is_equal_approx(house.global_basis * surface_normal):
				failures.append("L%d %s is on a stationary bay surface" % [level, kind])
			if not t2:
				var surface: String = {"stone": "Shelves", "meat": "Shelves", "coal": "Shelves",
					"slate": "Shelves", "metal": "Headers", "fuel": "Shelves"}.get(kind, "")
				if not surface.is_empty():
					var distance := mount_depth(label, house.parts[surface])
					if absf(distance - 0.008) > 0.001:
						failures.append("%s is %.4f m from the actual %s face" % [kind, distance, surface])
				else:
					var bay: Vector3 = house.bay_position(kind)
					if absf(face.y - bay.y - 0.008) > 0.001:
						failures.append("%s changed its stationary original deck height" % kind)
			positions[kind] = label.global_position
		for frame in 300:
			var orbit := float(frame) * 0.032
			world.camera.global_position = house.global_position + world.camera_follow_offset + Vector3(sin(orbit), 0.0, cos(orbit)) * 0.48
			world.actor.global_position = house.to_global(Vector3(sin(orbit) * 0.55, 0.0, cos(orbit) * 0.50))
			for kind: String in world.depot.labels:
				if world.depot.labels[kind].global_position.distance_to(positions[kind]) > 0.001:
					failures.append("L%d %s drifts with a moving observer" % [level, kind])
		world.camera.global_position = house.global_position + world.camera_follow_offset
		var counter = world.counter
		counter.set_active(true, book.settlement.served)
		counter._admit()
		comparison_stage = "arriving"
		for resolution: Vector2i in SCREENS:
			await _verify_screen(level, resolution)
		for tick in 480:
			counter.advance(1.0 / 60.0)
			if not counter.queue.is_empty() and counter.front_ready(int(counter.queue[0].order)): break
		comparison_stage = "ordering"
		for resolution: Vector2i in SCREENS:
			await _verify_screen(level, resolution)
		if not counter.queue.is_empty():
			var departure: Dictionary = counter.queue.pop_front()
			departure.request.hide()
			departure.leg = 0
			departure.food = []
			counter.leaving.append(departure)
			counter.advance(1.0 / 60.0)
		comparison_stage = "leaving"
		for resolution: Vector2i in SCREENS:
			await _verify_screen(level, resolution)
		counter.set_active(false, book.settlement.served)

	if queue_witnesses != 24: failures.append("Each screen must sample an active visitor for every visit stage")
	if minimum_visible < 3: failures.append("The populated stock labels stay visible")
	print("STOCK_LABEL_ANCHORS ", JSON.stringify({"minimum_visible": minimum_visible, "queue_witnesses": queue_witnesses, "failures": Array(failures)}))
	await Session.drain_field_audio(self, world)
	world.queue_free()
	await process_frame
	quit(int(not failures.is_empty()))
