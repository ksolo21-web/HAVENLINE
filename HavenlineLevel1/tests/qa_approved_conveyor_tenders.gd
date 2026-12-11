extends "res://tests/qa_core_camp_clearance.gd"

const TENDER_TEST := "res://tests/qa_approved_conveyor_tenders.gd"
const Workshop := preload("res://tests/qa_workshop_profile.gd")
const SUPPLY := "supply_conveyors"

func _initialize() -> void:
	if not Session.isolated(self, TENDER_TEST):
		run.call_deferred()

func expect(condition: bool, label: String) -> void:
	if not condition:
		failures.append(label)

func run() -> void:
	if not Workshop.install_earned_start(OS.get_cmdline_user_args(), 9):
		push_error("Could not install the earned L9 checkpoint")
		quit(1)
		return
	world = load("res://field_opening.tscn").instantiate()
	root.add_child(world)
	world.set_physics_process(false)
	while not world.get_node("BootWarmup").finished:
		await process_frame
	var book = world.inventory
	var line = world.settlement_loop.conveyors
	for prior_works in [false, true]:
		if prior_works:
			var project := "L9_project_1"
			for kind: String in book.Settlement.HAND_PRODUCTS:
				book.settlement.hand_products[kind] += int(book.remaining(project).get(kind, 0))
				var due: int = book.remaining(project).get(kind, 0)
				if due > 0: expect(book.payment(project, kind, false, due), "The works order accepts " + kind)
			var funded := Workshop.fund_legacy(book, [project])
			expect(funded and book.complete(project), "The independent L9 works order can be paid")
			world._finish_purchase("L9_project_1")
		line.menu.select(SUPPLY)
		verify_tender()
		line.menu.select(SUPPLY)
	line.menu.select(SUPPLY)
	expect(Workshop.fund_legacy(book, [SUPPLY]), "The supply tender accepts its ordinary materials")
	world._finish_purchase(SUPPLY)
	expect(book.complete(SUPPLY) and world.field_env.camp_layout_level == 9,
		"The supply receipt opens the L9 expansion")
	print("APPROVED_CONVEYOR_TENDERS ", JSON.stringify({"checked": checked, "failures": failures}))
	await Session.drain_field_audio(self, world)
	world.queue_free()
	await process_frame
	quit(int(not failures.is_empty()))

func verify_tender() -> void:
	var mark: Node3D = world.offer_floors[SUPPLY]
	var layout = world.camp_layout
	var aisles = world.settlement_loop.conveyors.network.aisles
	expect(world.inventory.offer_open(SUPPLY) and mark.is_visible_in_tree() and world.field_env.camp_layout_level == 8,
		"The unpaid supply tender is available inside extent 8")
	expect(ground(mark.global_position).is_equal_approx(Vector2(0.25, -7.60)),
		"The unpaid supply deck is at the approved L9 position")
	var deck := footprint(mark)
	expect(Catalog.fits_rect(world.field_env.camp_fence, deck.grow(Layout.CLEARANCE)),
		"The complete supply deck clears the pending palisade")
	for region in _regions():
		if region.name == SUPPLY: continue
		checked += 1
		var gap := _measure({"name": SUPPLY, "rect": deck}, region)
		expect(gap >= Layout.CLEARANCE, "Supply and %s have 0.33 m clearance (%.3f m)" % [region.name, gap])
	expect(mark.title.is_visible_in_tree() and not mark.title.text.is_empty() and mark.price.is_visible_in_tree(),
		"The supply deck displays its title and price")
	if aisles == null:
		failures.append("L9 has the operating meal network")
		return
	for rail: Array in aisles.rail_segments:
		var rail_bounds := Rect2(rail[0], Vector2.ZERO).expand(rail[1]).grow(rail[2])
		checked += 1
		expect(_clearance(deck, rail_bounds) >= Layout.CLEARANCE, "Supply clears live meal belt rails")
	var radius: float = world.layout.actor_radius
	var player_stance := false
	for cell: Vector2i in aisles.public_cells:
		var at: Vector2 = aisles._at(cell)
		if not deck.grow(Reach.NEAR + radius).has_point(at) or not aisles.disc_clear(at, radius): continue
		var feet: Vector3 = layout.on_ground(at)
		if Reach.payment_distance(mark, feet, radius) <= Reach.NEAR \
				and world.field_env.travel_clear(feet, mark.global_position, 0.10):
			player_stance = true
			break
	expect(player_stance, "The player can reach a payment stance on the public aisle")
	var worker_feet: Vector3 = world.survivor._assistance_stance(SUPPLY, mark)
	expect(aisles.route_out_ok(worker_feet, world.survivor.FOOT_RADIUS)
		and world.field_env.travel_clear(worker_feet, mark.global_position, 0.035),
		"The worker's actual transfer stance connects to the public aisle")
