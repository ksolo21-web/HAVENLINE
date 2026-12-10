extends SceneTree

const Scene := preload("res://field_opening.tscn")
const Session := preload("res://tests/lifecycle_test_profile.gd")
const Progress := preload("res://field_progression.gd")

var failures: Array[String] = []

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
	world.persist_requested = false
	var book = world.inventory
	book.staged = false
	var upgrades := [Progress.AXES] + Progress.ADDITIONAL_AXES
	var kit = world.character_kit
	for rung in 5:
		if rung > 0:
			var offer: String = upgrades[rung - 1]
			for kind: String in book.costs[offer]:
				var due: int = book.costs[offer][kind]
				book.carried[kind] += due
				check(book.payment(offer, kind, false, due), "Pay %s %s" % [offer, kind])
		var axes: int = book.equipped_axes()
		var damage := rung + 1
		var strength: int = [1, 1, 2, 2, 3][rung]
		check(axes == 1 + rung * 2 and damage < Progress.TRUCK_BLADE_DAMAGE, "Paid axe rung %d" % rung)
		kit.set_count(axes)
		kit.begin("axe")
		for boss: bool in [false, true]:
			var at := Vector3(17, 0, 21)
			var wolf = world.encounters._add(at, boss, 9000 + 2 * rung + int(boss), at)
			var hp: int = wolf.hp
			check(world.accept_contact(wolf) and wolf.hp == maxi(0, hp - damage), "%d axes, boss=%s" % [axes, boss])
			if wolf.hp > 0:
				check(not world.accept_contact(wolf), "No second hit on the same orbit lap")
			world.encounters._remove(wolf)
		for kind: String in ["wood", "stone"]:
			for handheld: bool in [false, true]:
				var id := "damage-%s-%d-%s" % [kind, rung, handheld]
				var at := Vector2(17.0 + int(handheld) * 4.0, 21 + rung * 2.0 + (1.0 if kind == "stone" else 0.0))
				var source = world.add_resource_source(id, kind, at)
				world.actor.global_position = source.global_position + Vector3.LEFT * 0.85
				var hit: bool
				if handheld:
					hit = world._land_gather_stroke(source).is_finite()
				else:
					kit.hit_geometry = world.surfaces[source][0]
					kit.hit_position = source.global_position + Vector3.UP * 0.32
					hit = world.accept_contact(source)
				check(hit and source.strikes == strength, "%d axes, %s, handheld=%s" % [axes, kind, handheld])
				world.unload_resource_source(id)
				await process_frame
	await Session.drain_field_audio(self, world)
	world.queue_free()
	await process_frame
	print("PAID_AXE_DAMAGE ", JSON.stringify(failures))
	quit(int(not failures.is_empty()))
