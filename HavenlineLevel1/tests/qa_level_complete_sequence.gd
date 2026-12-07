extends SceneTree

const Scene = preload("res://field_opening.tscn")
const Session = preload("res://tests/lifecycle_test_profile.gd")
const Transport = preload("res://tests/support/level_complete_session.gd")
const Grants = preload("res://field_level_complete_grants.gd")
class HeldPrepare extends "res://field_campaign_prepare.gd":
	var held := true
	func _init(host, ordinal: int) -> void:
		super(host, ordinal)
	func advance() -> void:
		if not held: super.advance()
	func ready() -> bool:
		return not held and super.ready()

const ITEM := {"id":"received","kind":"decor","qty":1,"label":"Confirmed pennant"}
var world
var sequence
var backend: Transport.Backend
var passed := 0
var failed := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		printerr("FAIL ", label)
		failed += 1

func tick(seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		sequence.advance(1.0 / 60.0)
		if i % 6 == 0: await process_frame

func completed(ordinal: int) -> void:
	sequence.clear()
	world.settlement_loop.announced_finish = false
	var rules = world.settlement_loop.Rules
	var book = world.inventory
	book.settlement.level = ordinal
	book.settlement.rescued = true
	book.settlement.served = 5
	book.settlement.processed_wood = 1
	book.settlement.worker_deliveries = 1
	if ordinal == 1:
		book.build_order.assign(rules.L1_EXIT)
		for id: String in book.build_order:
			book.paid[id] = book.costs[id].duplicate()
		world.camp_active = true
		world._apply_hearth(true, false)
		world.field_env.set_perimeter(3, false)
	else:
		var def = rules.Levels.by_ordinal(ordinal)
		book.build_order.assign(def.exit_conditions().paid.map(func(id): return def.purchase_key(id)))
		book.settlement.campaign = rules.CAMPAIGN.duplicate(true)

func run() -> void:
	Session.prepare_headless_fields(self)
	world = Scene.instantiate()
	root.add_child(world)
	Session._prime_headless_models(world.get_instance_id())
	world.set_physics_process(false)
	world.carry.set_physics_process(false)
	world.persist_requested = false
	sequence = world.settlement_loop.completion
	check(not OS.has_feature(Grants.TEST_FEATURE) and not sequence.backend.is_test(), "runtime fixture is opt-in")
	check(sequence.backend.confirm_level_complete({}).status == "pending" and sequence.backend.admit_next_level({}).status == "pending", "release seam fails closed")
	backend = Transport.inject(world)
	var hud = world.opening_hud
	completed(1)
	backend.confirmation = {"status":"pending"}
	world.settlement_loop.check_completion()
	check(world.events.any(func(row): return row.event == "level_complete"), "victory fires on the first beat")
	check(backend.confirm_count == 1 and hud.complete_rewards.text.is_empty() and not world.enter_next_level(), "confirm begins without grants or admission")
	var key: String = backend.last_confirm.idempotency_key
	await tick(3.0)
	check(hud.complete_caption.text == "Confirming camp record…" and not hud.complete_rewards.visible, "three-second pending stays empty")
	await tick(5.1)
	check(hud.complete_caption.text == "Couldn’t confirm the camp record." and hud.level_continue.text == "Retry" and world.inventory.settlement.level == 1, "eight-second timeout offers retry")
	backend.confirmation = {"status":"ok","grants":[ITEM], "sequence_seen":{"ordinary":true}}
	check(world.enter_next_level() and backend.last_confirm.idempotency_key == key, "retry preserves confirm key")
	await tick(0.1)
	check(hud.complete_rewards.text == ITEM.label and hud.complete_test_label.text.is_empty(), "render only confirmed content")
	check(sequence.prepare.stage.root.visible == false and not world.offer_floors.has("L2_project_1"), "prepared pads are hidden until admit")
	backend.admission = {"status":"retry"}
	check(world.enter_next_level() and world.inventory.settlement.level == 1 and hud.complete_rewards.visible, "admission failure keeps camp and grants")
	var admit_key: String = backend.last_admit.get("idempotency_key", "")
	backend.admission = {"status":"ok","next_level_admitted":true}
	check(world.enter_next_level() and backend.last_admit.get("idempotency_key", "") == admit_key, "admission retry preserves its separate key")
	check(world.inventory.settlement.level == 2 and not world.enter_next_level() and world.offer_floors.has("L2_project_1"), "successful admission swaps prebuilt pads once")
	completed(1)
	world.inventory.world_state.level_complete_seen = {"ordinary": true}
	backend.confirmation = {"status":"ok","grants":[],"sequence_seen":{"ordinary":true}}
	world.settlement_loop.check_completion()
	await tick(1.2)
	check(not sequence.skip and sequence.duration() == 3.6 and not sequence.can_admit(), "local seen cannot authorize a skip")
	check(hud.complete_rewards.text == "The camp is ready for Level 2.", "empty confirmation uses ready copy")
	sequence.prepare.cancel()
	var held := HeldPrepare.new(world, 2)
	sequence.prepare = held
	await tick(4.5)
	check(not sequence.can_admit() and hud.level_continue.disabled and hud.complete_caption.text == "Preparing the next stretch…",
		"the button stays disabled two seconds past ease-out while the layout is incomplete")
	check(not held.stage.root.visible and world.inventory.settlement.level == 1, "the delayed layout stays hidden")
	held.held = false
	await tick(0.5)
	check(sequence.can_admit() and sequence.camera_shift == 0 and world.inventory.settlement.level == 1, "ordinary first view waits after ease-out")
	completed(1)
	backend.confirmation = {"status":"ok","grants":[ITEM],"sequence_seen":{"ordinary":true},"previously_seen":true}
	world.settlement_loop.check_completion()
	check(sequence.skip and sequence.duration() == 0.8 and sequence.camera_shift == 0, "confirmed seen enables per-class toast")
	await tick(0.4)
	check(world.inventory.settlement.level == 1, "the full summary beat precedes automatic entry")
	sequence.screen_reader_active = func() -> bool: return true
	await tick(1.0)
	check(sequence.can_admit() and world.inventory.settlement.level == 1, "screen reader keeps the deliberate Continue action")
	sequence.screen_reader_active = func() -> bool: return false
	for frame in 360:
		if world.inventory.settlement.level == 2: break
		sequence.advance(1.0 / 60.0)
		await process_frame
	check(world.inventory.settlement.level == 2, "later ordinary viewing can advance after preparation")
	check(world.opening_hud.camp_dock.tab.is_empty(), "completion never opens a store")
	completed(10)
	backend.confirmation = {"status":"ok","grants":[{"id":"dog","kind":"pet","species":"dog","qty":1,"label":"Dog"}]}
	world.access.values.reduced_motion = true
	world.encounters.raids.clock.phase = "attack"
	world.settlement_loop.check_completion()
	await tick(0.6)
	check(sequence.compact and sequence.duration() == 1.2 and sequence.camera_shift == 0 and sequence.effects.embers == null and hud.level_complete_compact, "raid uses compact presentation")
	world.encounters.raids.clock.phase = "quiet"
	await tick(0.7)
	check(not sequence.compact and sequence.duration() == 4.8 and not sequence.skip and sequence.camera_shift == 0, "first dog chest runs the milestone timeline in reduced motion")
	completed(1)
	backend.confirmation = {"status":"rejected"}
	world.settlement_loop.check_completion()
	check(sequence.rejected and not hud.level_continue.visible and not world.enter_next_level(), "rejected confirm disables admission")
	sequence.clear()
	await Session.drain_field_audio(self, world)
	world.queue_free()
	await process_frame
	print("LEVEL_COMPLETE_SEQUENCE ", JSON.stringify({"passed":passed,"failed":failed}))
	quit(1 if failed else 0)
