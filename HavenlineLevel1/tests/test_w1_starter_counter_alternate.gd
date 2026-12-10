extends SceneTree

const Catalog = preload("res://field_camp_catalog.gd")
const Session = preload("res://tests/lifecycle_test_profile.gd")
const Scene = preload("res://field_opening.tscn")
const DEFAULT := Vector2(-3.925, -4.825)
const ALTERNATE := Vector2(-3.85, -3.80)
const PAID := ["center_hearth", "expansion_1", "storage_wood", "storage_stone",
	"storage_meat", "expansion_2", "camp_cooker"]
var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	if not Session.isolated(self, get_script().resource_path):
		run.call_deferred()

func expect(ok: bool, name: String) -> void:
	checks += 1
	if not ok:
		failures.append(name)
		push_error(name)

func park(world, at: Vector3) -> void:
	world.actor.global_position = at
	world.previous_dry_position = at
	world.actor.velocity = Vector3.ZERO

func run() -> void:
	var world = Scene.instantiate()
	root.add_child(world)
	world.set_physics_process(false)
	while not world.get_node("BootWarmup").finished:
		await process_frame
	for wolf in world.enemies.duplicate():
		world.encounters._remove(wolf)
	var book = world.inventory
	for id in PAID:
		for material in book.remaining(id):
			for n in int(book.remaining(id)[material]):
				book.collect("alt-counter-%s-%s-%d" % [id, material, n], material)
				book.payment(id, material, false)
		world._finish_purchase(id)
	world._apply_hearth(true, false)
	world.reveal_countdown = -1.0
	world._inventory_changed()
	world.settlement_loop.advance(1.0 / 60.0)
	var layout = world.camp_layout
	var counter = world.counter
	var default_gate: Vector3 = counter.civilian_gate_position()
	expect(layout.center("north_counter").is_equal_approx(DEFAULT), "default counter is unchanged")
	expect(counter.active, "the original purchase still enables the counter")
	var lane := Catalog.lane_rect(layout.plan(), ALTERNATE)
	expect(is_equal_approx(lane.size.x, 1.40) and is_equal_approx(lane.size.y, 5.95), "alternate retains the original interior service corridor")
	expect(layout.fits(lane) and layout.fits(layout.footprint("north_counter", ALTERNATE), .05),
		"alternate service corridor and counter fit the unmodified L1 fence")
	park(world, Vector3(3.0, 0, 3.0))
	var reason: String = layout.reason("north_counter", ALTERNATE)
	expect(reason.is_empty(), "authored alternate placement is accepted: " + reason)
	var moved: bool = layout.relocate("north_counter", ALTERNATE)
	expect(moved and layout.center("north_counter").distance_to(DEFAULT) > 1.0, "moves the paid counter over 1 m")
	expect(counter.civilian_gate_position().is_equal_approx(default_gate), "same 2.12 m civilian gate")
	expect(layout.snapshot().get("north_counter") == {"slot": "service.counter_w_alt"}, "durable snapshot has the correct site ID")
	var paid_before: Array = book.build_order.duplicate()
	var cash_before: int = world.inventory.till_balance()
	for tick in 1660:
		world.step_technical_gates(1.0 / 60.0)
		counter.advance(1.0 / 60.0)
		if counter.queue.size() == counter.CAPACITY and counter.front_ready(1):
			var last: Node3D = counter.queue.back().body
			if last.global_position.distance_to(counter.to_global(counter._slot(counter.CAPACITY - 1))) < .04:
				break
	expect(counter.front_ready(1) and not layout.fits(Rect2(Catalog.point(counter.exterior_route.front), Vector2(0.1, 0.1))),
		"real customer walks up to the exterior alternate counter")
	expect(counter.queue.size() == counter.CAPACITY, "all six guests can join the alternate lane")
	for i in counter.queue.size():
		var guest: Node3D = counter.queue[i].body
		expect(guest.global_position.distance_to(counter.to_global(counter._slot(i))) < .04,
			"guest %d stands at its authored 0.85 m queue pitch" % (i + 1))
	# Start a meal using real carried stock and the shipping worksite loop.
	book.collect("alt-counter-raw-meal", "meat")
	world.carry.sync()
	park(world, world.lakeshore.apron_position())
	for tick in 720:
		world._step_receivers()
		world.settlement_loop.works.advance(1.0 / 60.0)
		world.carry.advance(1.0 / 60.0)
		world.settlement_loop.advance(1.0 / 60.0)
		if book.settlement.cooked > 0: break
	expect(book.settlement.cooked == 1, "one actual roast cooks after the move")
	park(world, world.lakeshore.output_apron_position())
	for tick in 120:
		if int(book.settlement.held_meal) > 0: break
		world.settlement_loop.collect_meal()
		world.carry.advance(1.0 / 60.0)
	park(world, counter.service_point.global_position)
	for tick in 540:
		world.step_technical_gates(1.0 / 60.0)
		world._step_receivers()
		world.carry.advance(1.0 / 60.0)
		world.settlement_loop.advance(1.0 / 60.0)
		if int(book.settlement.served) > 0: break
	expect(book.settlement.served == 1 and book.settlement.cooked == 1, "real customer pays once at the alternate counter")
	expect(world.inventory.till_balance() == cash_before + 1, "sale creates exactly one counter cash unit")
	expect(book.build_order == paid_before and not world.persist_blocked, "moved counter adds no purchase and does not block saves")
	world.flush_saves()
	await Session.drain_field_audio(self, world)
	world.queue_free()
	for tick in 4: await process_frame
	var reopened = Scene.instantiate()
	root.add_child(reopened)
	reopened.set_physics_process(false)
	expect(reopened.camp_layout.center("north_counter").is_equal_approx(ALTERNATE),
		"fresh scene restores the same alternate position")
	expect(not reopened.persist_blocked and reopened.inventory.build_order == paid_before
		and reopened.inventory.settlement.served == 1 and reopened.inventory.till_balance() == cash_before + 1,
		"fresh scene restores the exact order, receipt and cash without replay")
	await Session.drain_field_audio(self, reopened)
	reopened.queue_free()
	for tick in 4: await process_frame
	print("STARTER_COUNTER_ALTERNATE ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(1 if not failures.is_empty() else 0)
