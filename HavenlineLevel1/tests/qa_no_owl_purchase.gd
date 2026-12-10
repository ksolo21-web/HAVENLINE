extends SceneTree

const Scene := preload("res://field_opening.tscn")
const Session := preload("res://tests/lifecycle_test_profile.gd")
const Settlement := preload("res://field_settlement.gd")
const ROOST := Vector3(3.15, 0.0, 9.75)
var failures: Array[String] = []

func _initialize() -> void:
	Session.prepare_headless_fields(self)
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok: failures.append(label)

func inspect(world, source: String) -> void:
	var works = world.settlement_loop.works
	world.actor.global_position = ROOST
	works.refresh()
	var former_plot = works.get("owl_plot")
	check(not is_instance_valid(former_plot) or not former_plot.visible, source + " no owl pad")
	check(works._site() != "owl_roost" and works.demand("owl_roost", "meat") == 0, source + " no owl worksite")
	var dock = world.opening_hud.camp_dock
	for tab: String in ["Build", "Survivors"]:
		dock.toggle(tab)
		check(not dock.commands.any(func(row): return row[1] == "owl_roost"), source + " no " + tab + " roost row")
		if source == "v18" and tab == "Build":
			check(dock.commands.any(func(row): return row[1] == "L2_project_1"), "L2 Build rows are live before checking owl absence")
		dock.dismiss(false)
	world.world_map.data.refresh()
	check(not world.world_map.data.markers.has("owl-roost"), source + " no roost marker")
	check(not world.settlement_loop.hint("", false).to_lower().contains("owl"), source + " no owl objective")

func run() -> void:
	var world = Scene.instantiate()
	root.add_child(world)
	Session._prime_headless_models(world.get_instance_id())
	world.set_physics_process(false)
	world.carry.set_physics_process(false)
	world.persist_requested = false
	world._apply_hearth(true, false)
	inspect(world, "fresh")
	var fixture: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/w1_l02_start_v18.json"))
	check(fixture.version == 18 and world.inventory.restore(fixture), "authored v18 fixture restores")
	check(world.inventory.settlement.owl_hits == 0, "no owl combat receipt in the old save")
	inspect(world, "v18")
	var journal: Dictionary = world.inventory.settlement.duplicate(true)
	var order := ["center_hearth", "expansion_1", "storage_wood", "storage_stone", "storage_meat", "expansion_2", "watchtower", "orbit_upgrade", "camp_cooker", "saw_bench", "quarry_drill"]
	journal.rescued = true
	journal.worker_deliveries = 1
	journal.served = 1
	journal.processed_wood = 1
	journal.processed_stone = 1
	check(Settlement.legacy_ready_to_continue(journal, order), "legacy restore accepts the other earned receipts without owl combat")
	for ordinal in range(1, 11):
		journal.level = ordinal
		if ordinal == 1:
			check(Settlement.current_exit_met(journal, Settlement.L1_EXIT), "L1 exit needs no owl")
			continue
		var definition = Settlement.Levels.by_ordinal(ordinal)
		journal.served = int(journal.campaign.start_served) + definition.customer_demands()
		var required: Array = definition.exit_conditions().paid.map(func(id): return definition.purchase_key(id))
		check(Settlement.current_exit_met(journal, required), "L%d exit needs no owl" % ordinal)
	await Session.drain_field_audio(self, world)
	world.queue_free()
	await process_frame
	print("NO_OWL_PURCHASE ", JSON.stringify(failures))
	quit(int(not failures.is_empty()))
