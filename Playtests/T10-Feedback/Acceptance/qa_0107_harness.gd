extends RefCounted
## Shared setup for the 0.10.7 playground acceptance tests.
## These scripts exercise the overlaid 0.10.7 sources (T10-Feedback/Source,
## Checkpoint-Update, then Crude-Oil-and-Blades/Source). They do not patch game code.

const OPENING := "res://field_opening.tscn"
const PROFILE := preload("res://opening_save.gd")
## Docs/Production/PERFORMANCE_BUDGETS.json on origin/main, frame_contract.frame_time_ms.
## 16.6667 ms applies to busy screens and steady play.
## Startup after the player can move: 50 ms hitch cap. That cap comes from coordinator
## Alfred, 30 Nov 2026, 8:59 AM ET (America/New_York, EST). It is not in PERFORMANCE_BUDGETS.json.
## A loading screen before the player can move is allowed and is not scored against either cap.
const FRAME_BUDGET_MS := 16.6667
const FRAME_BUDGET_US := 16667
const STARTUP_AFTER_MOVE_BUDGET_MS := 50.0
const STARTUP_AFTER_MOVE_BUDGET_US := 50000
const CAMP_CORE := ["center_hearth", "expansion_1", "storage_wood", "storage_stone", "storage_meat", "expansion_2"]

static func configure_profile(tree: SceneTree) -> bool:
	var guard := PROFILE.new()
	if not guard.configure(OS.get_cmdline_user_args()):
		printerr("QA_0107 missing or invalid --l1-disposable-profile")
		tree.quit(4)
		return false
	return true

static func open_field(tree: SceneTree) -> Node3D:
	if OS.has_environment("T10_OVERLAY"):
		var packed: bool = ProjectSettings.load_resource_pack(OS.get_environment("T10_OVERLAY"))
		print("loaded overlay ", packed, " path=", OS.get_environment("T10_OVERLAY"))
		if not packed:
			printerr("BOOT_FAIL T10_OVERLAY did not load")
			tree.quit(5)
			return null
	if not ResourceLoader.exists(OPENING):
		printerr("BOOT_FAIL missing ", OPENING)
		tree.quit(5)
		return null
	var packed_scene := load(OPENING)
	if packed_scene == null:
		printerr("BOOT_FAIL could not load ", OPENING, " — the 0.10.7 playground runtime pack is required (T10_OVERLAY)")
		tree.quit(5)
		return null
	var field: Node3D = packed_scene.instantiate()
	if field == null or not ("persist_blocked" in field):
		printerr("BOOT_FAIL field_opening.tscn instantiated without the opening script (playground runtime differs from HavenlineLevel1; set T10_OVERLAY to the desktop validation pack)")
		tree.quit(5)
		return null
	tree.root.add_child(field)
	tree.current_scene = field
	return field

static func wait_physics(tree: SceneTree, count: int) -> void:
	for _i in count:
		await tree.physics_frame

static func drain(tree: SceneTree, field: Node) -> void:
	if field.has_method("set_physics_process"):
		field.set_physics_process(false)
	if "carry" in field and field.carry and field.carry.has_method("set_physics_process"):
		field.carry.set_physics_process(false)
	if "sound" in field and field.sound and field.sound.has_method("stop_playback"):
		field.sound.stop_playback()
	for _i in 12:
		OS.delay_msec(20)
		await tree.process_frame

static func close_field(tree: SceneTree, field: Node) -> void:
	await drain(tree, field)
	field.queue_free()
	for _i in 3:
		await tree.process_frame

static func fund(field: Node, id: String) -> bool:
	var book = field.inventory
	if not book.remaining(id):
		return book.complete(id) and not field.persist_blocked
	for kind in book.remaining(id):
		var due: int = book.remaining(id)[kind]
		if kind in book.KINDS:
			for index in due:
				book.collect("%s-%s-qa0107-%d" % [id, kind, index], kind)
			if not book.payment(id, kind, false, due):
				return false
		else:
			var raw := "wood" if kind == "planks" else "stone"
			book.settlement["processed_" + raw] += due
			for index in due:
				var token := "%s-%s-qa0107-%d" % [id, kind, index]
				book.collected[token] = raw
			book.settlement.hand_products[kind] += due
			if not book.payment(id, kind, false, due):
				return false
	field._inventory_changed()
	if field.persist_blocked:
		return false
	if field.has_method("_finish_purchase"):
		field._finish_purchase(id)
	return book.complete(id)

static func fund_all(field: Node, ids: Array) -> Dictionary:
	var out := {}
	for id in ids:
		out[id] = fund(field, String(id))
	return out

static func give_carried(field: Node, kind: String, count: int, tag: String) -> void:
	for index in count:
		field.inventory.collect("%s-%s-%d" % [tag, kind, index], kind)

static func aim(field: Node, point: Vector3, angle := 0.0) -> void:
	field.actor.global_position = point
	field.actor.velocity = Vector3.ZERO
	field.actor.rotation.y = angle
	if "camera" in field and field.camera:
		field.camera.global_position = point + field.camera_follow_offset

static func sides_and_corners(center: Vector3, half_x: float, half_z: float, standoff: float) -> Array:
	## Eight approaches: four side midpoints and four corners, just outside the rect.
	var out: Array = []
	var hx := half_x + standoff
	var hz := half_z + standoff
	out.append({"name": "north", "at": center + Vector3(0, 0, -hz), "angle": 0.0})
	out.append({"name": "south", "at": center + Vector3(0, 0, hz), "angle": PI})
	out.append({"name": "east", "at": center + Vector3(hx, 0, 0), "angle": PI * 0.5})
	out.append({"name": "west", "at": center + Vector3(-hx, 0, 0), "angle": -PI * 0.5})
	out.append({"name": "northeast", "at": center + Vector3(hx, 0, -hz), "angle": PI * 0.25})
	out.append({"name": "northwest", "at": center + Vector3(-hx, 0, -hz), "angle": -PI * 0.25})
	out.append({"name": "southeast", "at": center + Vector3(hx, 0, hz), "angle": PI * 0.75})
	out.append({"name": "southwest", "at": center + Vector3(-hx, 0, hz), "angle": -PI * 0.75})
	return out

static func measure_tick_us(field: Node) -> int:
	var start := Time.get_ticks_usec()
	field._physics_process(1.0 / 60.0)
	return Time.get_ticks_usec() - start

## Safe text for values that may be a Dictionary (context.descriptor) or a String.
## Typed String() on a Dictionary is a SCRIPT ERROR in Godot 4 and must not be used.
static func describe(value) -> String:
	if value == null:
		return ""
	if value is String or value is StringName:
		return str(value)
	if value is Dictionary:
		var identity: Variant = value.get("identity", "")
		if str(identity) != "":
			return str(identity)
		var kind := str(value.get("kind", ""))
		var id := str(value.get("id", ""))
		if kind != "" or id != "":
			return ("%s:%s" % [kind, id]).rstrip(":")
		return str(value)
	return str(value)

## Payment plots that are not camp buildings live on offer_floors, or, for the
## survivor (and similar custom pads), on settlement_loop.works. camp_layout.center()
## errors for those ids because original[] only holds building names (NAMES).
static func offer_floor(field: Node, id: String) -> Node3D:
	if field == null:
		return null
	if "offer_floors" in field and field.offer_floors is Dictionary and field.offer_floors.has(id):
		var mark = field.offer_floors[id]
		if mark is Node3D and is_instance_valid(mark):
			return mark
	var survivor_id := "survivor_plot"
	if "Progress" in field and field.Progress:
		survivor_id = String(field.Progress.SURVIVOR)
	if (id == survivor_id or id == "survivor_plot") and "settlement_loop" in field and field.settlement_loop:
		var works = field.settlement_loop.works if "works" in field.settlement_loop else null
		if works and "plot" in works and works.plot is Node3D and is_instance_valid(works.plot):
			return works.plot
	return null

## required: keys that must be recorded. A missing key fails the suite (exit 1)
## so a SCRIPT ERROR that aborts a probe cannot hide behind exit 0.
static func finish(tree: SceneTree, suite: String, checks: Dictionary, required: Array = []) -> void:
	for key in required:
		var name := String(key)
		if not checks.has(name):
			checks[name] = false
			printerr("FAILED required assert was not recorded: ", name)
	var failed: Array = []
	for key in checks:
		if not checks[key]:
			failed.append(key)
	print("QA_0107 ", suite, " ", JSON.stringify({"checks": checks, "failed": failed, "passed": failed.is_empty()}))
	tree.quit(0 if failed.is_empty() else 1)
