extends SceneTree

const Session := preload("res://tests/lifecycle_test_profile.gd")
const TEST := "res://tests/qa_stock_label_anchors.gd"
const SCREENS := [Vector2i(1080, 2520), Vector2i(1968, 2184), Vector2i(1080, 2520), Vector2i(948, 1048)]

var world
var failures := PackedStringArray()
var minimum_visible := 100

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
	for first: String in label_rects:
		for second: String in label_rects:
			if first >= second: continue
			if label_rects[first].intersects(label_rects[second]):
				failures.append("L%d %s %s overlaps %s" % [level, size, first, second])
		if label_rects[first].intersects(world.opening_hud.counts_area):
			failures.append("L%d %s %s overlaps the resource bar" % [level, size, first])
		var objective: Control = world.opening_hud.objective
		if objective.is_visible_in_tree() and label_rects[first].intersects(objective.get_global_rect()):
			failures.append("L%d %s %s overlaps the objective" % [level, size, first])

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
			var bay: Vector3 = house.bay_position(kind)
			var face: Vector3 = house.bay_label_position(kind)
			if not house.is_ancestor_of(label) or label.global_position.distance_to(face) > 0.01 or absf(face.y - bay.y - 0.008) > 0.001:
				failures.append("L%d %s is on a stationary bay surface" % [level, kind])
			positions[kind] = label.global_position
		for frame in 300:
			var orbit := float(frame) * 0.032
			world.camera.global_position = house.global_position + world.camera_follow_offset + Vector3(sin(orbit), 0.0, cos(orbit)) * 0.48
			world.actor.global_position = house.to_global(Vector3(sin(orbit) * 0.55, 0.0, cos(orbit) * 0.50))
			for kind: String in world.depot.labels:
				if world.depot.labels[kind].global_position.distance_to(positions[kind]) > 0.001:
					failures.append("L%d %s drifts with a moving observer" % [level, kind])
		world.camera.global_position = house.global_position + world.camera_follow_offset
		for resolution: Vector2i in SCREENS:
			await _verify_screen(level, resolution)
	if minimum_visible < 3: failures.append("The populated stock labels stay visible")
	print("STOCK_LABEL_ANCHORS ", JSON.stringify({"minimum_visible": minimum_visible, "failures": Array(failures)}))
	await Session.drain_field_audio(self, world)
	world.queue_free()
	await process_frame
	quit(int(not failures.is_empty()))
