extends "res://tests/field_route.gd"

const Scene = preload("res://field_opening.tscn")
const Session = preload("res://tests/lifecycle_test_profile.gd")
const WorkshopProfile = preload("res://tests/qa_workshop_profile.gd")
const Progress = preload("res://field_progression.gd")
const PAID := ["center_hearth", "expansion_1", "storage_wood"]
var checks := {}

func verify(id: String, correct: bool) -> void:
	checks[id] = correct
	if not correct:
		push_error(id)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() == 1 and not WorkshopProfile.install_legacy_start(args, PAID):
		quit(2)
		return
	field = Scene.instantiate()
	root.add_child(field)
	await physics_frame
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	field.persist_requested = false
	var book = field.inventory
	for offer in PAID:
		var needs: Dictionary = book.remaining(offer)
		for kind: String in needs:
			var due := int(needs[kind])
			if due <= 0: continue
			for index in due:
				book.collect("rescue-pay-%s-%s-%d" % [offer, kind, index], kind)
			book.payment(offer, kind, false, due)
	book.carried.wood = 0
	book.stored.wood = 22
	book.settlement.survivor_wood = 0
	book.settlement.rescued = false
	book.settlement.survivor_paid = false
	field.camp_active = true
	field.settlement_loop.works.refresh()
	var works = field.settlement_loop.works
	verify("the storehouse can fund a rescue", book.storage_open("wood") and works.plot.visible)
	verify("the rescue starts with 220 stored wood and empty hands", Progress.units(book.stored.wood) == 220 and book.carried.wood == 0)
	var pad: Node3D = field.settlement_loop.works.plot
	field.actor.global_position = pad.global_position
	var funded := false
	for _frame in 240:
		field.settlement_loop.works.advance(1.0 / 60.0)
		field.carry.advance(1.0 / 60.0)
		if Progress.units(book.settlement.survivor_wood) >= 80:
			funded = true
			break
	verify("standing on the rescue pad funds 80 wood from storage", funded and Progress.units(book.settlement.survivor_wood) == 80)
	verify("storage keeps the remaining 140 wood", Progress.units(book.stored.wood) == 140 and book.carried.wood == 0)
	await Session.drain_field_audio(self, field)
	field.queue_free()
	for _frame in 4:
		await process_frame
	print("RESCUE_STORAGE ", JSON.stringify({"checks": checks}))
	quit(1 if checks.values().has(false) else 0)
