extends SceneTree

const Scene := preload("res://field_opening.tscn")
const Session := preload("res://tests/lifecycle_test_profile.gd")
const Floor := preload("res://field_offer_floor.gd")
var failures: Array[String] = []
var checked := 0

func _initialize() -> void:
	Session.prepare_headless_fields(self)
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok: failures.append(label)

func run() -> void:
	var world = Scene.instantiate()
	root.add_child(world)
	Session._prime_headless_models(world.get_instance_id())
	world.set_physics_process(false)
	world.carry.set_physics_process(false)
	world.persist_requested = false
	var book = world.inventory
	var hud = world.opening_hud
	for ordinal in range(1, 11):
		var level = world.Progress.Levels.by_ordinal(ordinal)
		for key: String in level.offers():
			var id: String = level.purchase_key(key)
			var definition: Dictionary = level.offer_definition(key)
			if not book.costs.has(id) or id in [world.Progress.GARAGE, world.Progress.TRUCK]: continue
			var mark := Floor.new()
			world.field_env.add_child(mark)
			mark.install_custom(world.field_env, id, world.actor.global_position, definition.title, book.costs[id].keys())
			for payment: float in [0.0, 0.5, 1.0]:
				var tag := "L%d %s %.1f" % [ordinal, id, payment]
				var total := 0
				var paid := 0
				for kind: String in book.costs[id]:
					var amount := int(book.costs[id][kind])
					book.paid[id][kind] = floori(float(amount) * payment)
					total += amount
					paid += int(book.paid[id][kind])
				mark.set_due(book, id, true)
				var hint: String = world.build_hint(id, mark)
				hud.field_status(book.carried, hint, "", id)
				var dock: String = hud.camp_dock.offer_copy(id)
				var due_text: String = world.Progress.price_text(book.remaining(id))
				check(due_text.is_empty() or dock.ends_with(due_text), tag + " dock price")
				check(is_equal_approx(hud.payment_track.value, float(paid) / maxi(1, total)), tag + " objective progress")
				for kind: String in book.costs[id]:
					var units: int = world.Progress.price_units(kind, int(book.remaining(id).get(kind, 0)))
					var label := mark.price.get_node(kind) as Label3D
					check(int(label.text.get_slice(" ", 0)) == units, tag + " " + kind + " pad")
					if units == 0: continue
					check(hud.ticket.costs.any(func(row): return row.kind == kind and int(row.amount) == units), tag + " " + kind + " ticket")
				checked += 1
			mark.free()
	check(checked > 100, "exercise the authored bills across all ten levels")
	await Session.drain_field_audio(self, world)
	world.queue_free()
	await process_frame
	print("OFFER_PRICE_ALIGNMENT ", JSON.stringify({"checked":checked, "failures":failures}))
	quit(int(not failures.is_empty()))
