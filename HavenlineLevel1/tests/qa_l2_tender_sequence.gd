extends SceneTree

const Session := preload("res://tests/lifecycle_test_profile.gd")
const Workshop := preload("res://tests/qa_workshop_profile.gd")
const EAST := "L2_project_1"
const TENDER := "L2_project_2"
const TEST := "res://tests/qa_l2_tender_sequence.gd"
const STEPS := ["before", "partial", "present", "reopen", "finished"]

var field
var failures := PackedStringArray()

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, label: String) -> void:
	if not condition:
		failures.append(label)
		push_error(label)

func check_absent() -> void:
	check(not field.offer_floors.has(TENDER), "L2 second tender has no scene node")
	check(not field.carry.receivers.has(TENDER), "L2 second tender has no payment receiver")
	check(not field.inventory.offer_open(TENDER), "L2 second tender cannot receive payment")
	check(field.next_project != TENDER and field.tutorial.active_step != TENDER,
		"L2 second tender is absent from both objective selections")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var step: String = args[-1] if not args.is_empty() else ""
	if not step in STEPS:
		var profile := Session.make_directory()
		var status := 0
		for phase: String in STEPS:
			status = Session.child(TEST, profile, phase)
			if status: break
		Session.remove_owned(profile)
		quit(status)
		return
	if step == "before" and not Workshop.install_earned_start(args, 2):
		push_error("Could not install the earned L2 checkpoint")
		quit(1)
		return
	Session.prepare_headless_fields(self)
	field = load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	while not field.get_node("BootWarmup").finished: await process_frame
	var book = field.inventory
	check(book.settlement.level == 2 and not field.persist_blocked, "An earned v18 Level 2 checkpoint reopened")
	match step:
		"before":
			check_absent()
			check(book.offer_open(EAST), "The first tender can be paid independently")
			check(book.collect("east-deposit", "wood") and book.payment(EAST, "wood", false), "East wing accepts a partial receipt")
			check_absent()
			save_checkpoint("The partial East wing receipt saves")
		"partial":
			check_absent()
			check(book.paid[EAST].wood == 1 and not book.complete(EAST), "The partial East wing receipt survives cold load")
			check(Workshop.fund_legacy(book, [EAST]) and book.complete(EAST), "East wing finishes without the second tender")
			check_absent()
			field._finish_purchase(EAST)
			check(field.showing_plot, "The fixture exercised the animated East wing build")
			check_absent()
			for tick in 120:
				if field.offer_floors.has(TENDER): break
				await physics_frame
			check_present()
			save_checkpoint("The completed East wing saves")
		"present", "reopen":
			check_present()
			if step == "present":
				verify_readout()
				check(book.collect("second-deposit", "stone") and book.payment(TENDER, "stone", false),
					"The second tender accepts payment after the East wing is built")
				save_checkpoint("The second tender's partial payment saves")
			else:
				check(book.paid[TENDER].stone == 1, "The second tender's partial payment survives cold load")
				field.offer_floors[TENDER].set_deck_yaw(PI * 0.5)
				check(Workshop.fund_legacy(book, [TENDER]) and book.complete(TENDER),
					"The second tender accepts the rest of its payment")
				field._finish_purchase(TENDER)
				check_finished()
				save_checkpoint("The commissioned stone pile and its receipt save")
		"finished":
			check_finished()
	print("L2_TENDER ", step, " ", failures)
	field.set_physics_process(false)
	await Session.drain_field_audio(self, field)
	field.free()
	quit(int(not failures.is_empty()))

func save_checkpoint(label: String) -> void:
	field._persist_world()
	field.flush_saves()
	check(not field.persist_blocked, label)

func check_present() -> void:
	var earlier: Node3D = field.campaign_pieces.get(EAST)
	var tender: Node3D = field.offer_floors.get(TENDER)
	check(is_instance_valid(earlier) and earlier != field.offer_floors.get(EAST) and not field.showing_plot,
		"The East wing finished its reveal with the commissioned model present")
	check(is_instance_valid(tender) and tender.is_visible_in_tree(), "The second tender is visible after the first model")
	check(field.inventory.offer_open(TENDER) and is_instance_valid(tender) and field.carry.receivers.get(TENDER) == tender,
		"The second tender is registered for payment after the reveal")

func verify_readout() -> void:
	var tender: Node3D = field.offer_floors.get(TENDER)
	if not is_instance_valid(tender): return
	var yaw := tender.rotation.y
	var heading: Vector3 = tender.readout.global_basis.z
	tender.set_deck_yaw(yaw + PI * 0.5)
	check(tender.readout.global_basis.z.is_equal_approx(heading), "A quarter-turn keeps the tender title and prices aligned")
	tender.set_deck_yaw(yaw)

func check_finished() -> void:
	var tender: Node3D = field.offer_floors.get(TENDER)
	var art: Node3D = field.campaign_pieces.get(TENDER)
	check(field.inventory.complete(TENDER) and is_instance_valid(tender) and is_instance_valid(art)
		and art != tender and is_zero_approx(tender.rotation.y),
		"The commissioned stone pile has its authored pose both live and after cold load")
