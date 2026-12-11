extends "res://tests/qa_core_camp_clearance.gd"

const TENDER_TEST := "res://tests/qa_l7_meal_tender.gd"
const Workshop := preload("res://tests/qa_workshop_profile.gd")
const FIRST_WORKS := "L7_project_1"
const MEAL := "meal_conveyor"

func _initialize() -> void:
	if not Session.isolated(self, TENDER_TEST): run.call_deferred()

func expect(condition: bool, label: String) -> void:
	if not condition: failures.append(label)

func expect_locked(mark: Node3D) -> void:
	var book = world.inventory
	var menu = world.settlement_loop.conveyors.menu
	menu.select(MEAL)
	expect(not book.offer_open(MEAL), "The first works receipt is required before offering the meal tender")
	expect(not book.gem_plot_open(MEAL), "A gem quote cannot bypass the receipt")
	expect(not mark.is_visible_in_tree() and menu.selected != MEAL, "The locked meal deck cannot be selected or shown")
	expect(not book.payment(MEAL, "wood", false), "The locked meal tender cannot take wood")

func verify_tender(mark: Node3D) -> void:
	var layout = world.camp_layout
	var deck := footprint(mark)
	var point := ground(mark.global_position)
	expect(point.is_equal_approx(Vector2(-3.10, 1.45)), "The unpaid meal deck uses the approved L7 coordinates")
	expect(mark.title.is_visible_in_tree() and not mark.title.text.is_empty() and mark.price.is_visible_in_tree(),
		"The meal deck displays its title and price")
	var floor: Rect2 = layout.bounds().grow(-float(world.layout.actor_radius) - 0.18)
	var connected: Dictionary = layout._vehicle_walkable_floor(floor, layout.obstacles())
	_inspect("L7 selected meal deck", mark, floor, connected, gate_sweeps())
	for region in _regions():
		if region.name == MEAL: continue
		checked += 1
		var gap := _measure({"name": MEAL, "rect": deck}, region)
		expect(gap >= Layout.CLEARANCE, "Meal tender clears %s by 0.33 m (%.3f m)" % [region.name, gap])
	var worker_feet: Vector3 = world.survivor._assistance_stance(MEAL, mark)
	var path: PackedVector2Array = layout.walking_path(world.depot.apron.global_position, worker_feet, world.survivor.FOOT_RADIUS)
	expect(not path.is_empty() and path[-1].is_equal_approx(ground(worker_feet)),
		"The survivor's actual transfer stance is connected to the storehouse")

func run() -> void:
	if not Workshop.install_earned_start(OS.get_cmdline_user_args(), 7):
		push_error("Could not install the earned L7 checkpoint")
		quit(1)
		return
	world = load("res://field_opening.tscn").instantiate()
	root.add_child(world)
	world.set_physics_process(false)
	while not world.get_node("BootWarmup").finished:
		await process_frame
	var book = world.inventory
	var menu = world.settlement_loop.conveyors.menu
	var mark: Node3D = world.offer_floors[MEAL]
	expect(book.offer_open(FIRST_WORKS) and world.field_env.camp_layout_level == 6,
		"The first works order is available before the fence expands")
	expect(book.collect("l7-meal-locked-probe", "wood"), "A carried wood parcel is available")
	expect_locked(mark)
	expect(book.payment(FIRST_WORKS, "wood", false), "The works order accepts a partial payment")
	world._refresh_field()
	expect_locked(mark)
	for kind: String in book.Settlement.HAND_PRODUCTS:
		var due: int = book.remaining(FIRST_WORKS).get(kind, 0)
		if due <= 0: continue
		book.settlement.hand_products[kind] += due
		expect(book.payment(FIRST_WORKS, kind, false, due), "The first works order accepts " + kind)
	expect(Workshop.fund_legacy(book, [FIRST_WORKS]) and book.complete(FIRST_WORKS), "The first works receipt lands")
	world._finish_purchase(FIRST_WORKS)
	expect(book.offer_open(MEAL) and world.field_env.camp_layout_level == 6,
		"The receipt opens the meal tender while the fence is still at extent 6")
	menu.select(MEAL)
	expect(menu.selected == MEAL and mark.is_visible_in_tree(), "The unlocked meal tender can be selected")
	verify_tender(mark)
	expect(Workshop.fund_legacy(book, [MEAL]), "The meal tender accepts its ordinary materials")
	world._finish_purchase(MEAL)
	expect(book.complete(MEAL) and world.field_env.camp_layout_level == 7, "Only the meal receipt opens the L7 expansion")
	print("SEQUENTIAL_MEAL_TENDER ", JSON.stringify({"checked": checked, "failures": failures}))
	await Session.drain_field_audio(self, world)
	world.queue_free()
	await process_frame
	quit(int(not failures.is_empty()))
