extends SceneTree
## Warden PR #191 F1: hidden conveyor tenders must not block authored machine
## slots, while visible or offered tenders still do. Boots the earned L2, L5
## and L9 v18 starts in a disposable profile (tests/lifecycle_test_profile.gd).

const Session := preload("res://tests/lifecycle_test_profile.gd")
const Workshop := preload("res://tests/qa_workshop_profile.gd")
const Rules := preload("res://field_progression.gd")
const Catalog := preload("res://field_camp_catalog.gd")
const TEST := "res://tests/qa_hidden_conveyor_pads.gd"
const SUPPLY := "supply_conveyors"

var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	if not Session.isolated(self, TEST): run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures.append(label)

func xz(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)

func clear_profile() -> void:
	var store := preload("res://field_save.gd").new()
	if not store.configure(OS.get_cmdline_user_args()): return
	for name in DirAccess.get_files_at(store.directory):
		if name != "L1-DISPOSABLE": DirAccess.remove_absolute(store.directory.path_join(name))

func boot(level: int):
	clear_profile()
	if not Workshop.install_earned_start(OS.get_cmdline_user_args(), level):
		check(false, "L%d start installs" % level)
		return null
	var world = load("res://field_opening.tscn").instantiate()
	root.add_child(world)
	world.set_physics_process(false)
	while not world.get_node("BootWarmup").finished: await process_frame
	return world

func drop(world) -> void:
	await Session.drain_field_audio(self, world)
	world.queue_free()
	await process_frame
	await process_frame

## True when the fixed clearance list holds this pad's rectangle at `at`.
func reserves(world, pad: Node3D, at: Vector2) -> bool:
	var layout = world.camp_layout
	var want: Rect2 = layout._plot_rect(pad, at)
	for rect: Rect2 in layout._fixed_clearance(layout.center(layout.COUNTER), "camp_cooker", Vector3.INF):
		if rect.is_equal_approx(want): return true
	return false

func slot_reason(world, id: String) -> String:
	return world.camp_layout.reason(id, world.camp_layout.center(id), {}, false)

func run() -> void:
	var expected := {2: ["camp_cooker"], 5: ["camp_cooker", "quarry_drill"], 9: ["camp_cooker"]}
	for level in [2, 5, 9]:
		var world = await boot(level)
		if world == null: continue
		var layout = world.camp_layout
		check(int(world.inventory.settlement.level) == level, "L%d start loaded" % level)
		for id in Rules.LINES:
			var pad: Node3D = world.offer_floors[id]
			if not world.inventory.offer_open(id):
				check(not pad.visible, "L%d %s is hidden while not offered" % [level, id])
		for id in expected[level]:
			var why := slot_reason(world, id)
			check(layout.owned(id) and why.is_empty(), "L%d %s is valid at its authored center (reason=%s)" % [level, id, why])
		if level == 9:
			await offered_and_visible_still_block(world)
		if level == 5:
			visible_unoffered_still_blocks(world)
		await drop(world)
	print("HIDDEN_CONVEYOR_PADS ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(int(not failures.is_empty()))

# L9: supply_conveyors is offered but hidden until selected.
func offered_and_visible_still_block(world) -> void:
	var layout = world.camp_layout
	var pad: Node3D = world.offer_floors[SUPPLY]
	check(world.inventory.offer_open(SUPPLY) and not pad.visible, "L9 supply tender is offered but hidden")
	var tender: Vector2 = Catalog.conveyor_tender(SUPPLY, world.inventory.settlement.level, world.field_env.camp_layout_level)
	check(tender.is_finite(), "L9 supply tender has an authored position")
	# An offered tender reserves where it will appear, even while hidden.
	check(reserves(world, pad, tender), "L9 offered hidden tender still reserves its authored site")
	world.settlement_loop.conveyors.menu.select(SUPPLY)
	for i in 5: await process_frame
	check(pad.is_visible_in_tree() and xz(pad.global_position).is_equal_approx(tender), "L9 selected supply tender is shown at its authored position")
	check(reserves(world, pad, tender), "L9 visible offered tender still reserves its site")
	var why := slot_reason(world, "camp_cooker")
	check(why.is_empty(), "L9 cooker slot stays valid with the tender shown (reason=%s)" % why)
	# Put the visible tender back over the cooker slot: it must block again.
	var shown: Vector3 = pad.global_position
	pad.global_position = Vector3(0.25, shown.y, -3.85)
	why = slot_reason(world, "camp_cooker")
	check(why == "door", "L9 visible tender over the cooker slot blocks it (reason=%s)" % why)
	pad.global_position = shown
	check(slot_reason(world, "camp_cooker").is_empty(), "L9 cooker slot valid again after the tender returns")

# L5: a tender that is shown but not offered (defensive) still blocks.
func visible_unoffered_still_blocks(world) -> void:
	var pad: Node3D = world.offer_floors[SUPPLY]
	check(not world.inventory.offer_open(SUPPLY) and not pad.visible, "L5 supply tender hidden and not offered")
	pad.visible = true
	var why := slot_reason(world, "camp_cooker")
	check(why == "door", "L5 visible unoffered tender over the cooker slot blocks it (reason=%s)" % why)
	pad.visible = false
	check(slot_reason(world, "camp_cooker").is_empty(), "L5 cooker slot valid again once the tender hides")
