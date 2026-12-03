extends SceneTree

const Scene = preload("res://field_opening.tscn")
const Session = preload("res://tests/lifecycle_test_profile.gd")
const Ledger = preload("res://field_inventory.gd")
const Save = preload("res://field_save.gd")
var field: Node3D
var checks := {}

func _initialize() -> void:
	call_deferred("run")

func check(label: String, result: bool) -> void:
	checks[label] = result
	if not result: push_error(label)

func enter(play := true) -> void:
	field = Scene.instantiate()
	root.add_child(field)
	current_scene = field
	field.set_physics_process(play)
	for i in 10: await physics_frame
	for wolf in field.enemies.duplicate(): field.encounters._remove(wolf)
	field.encounters.remaining = 240.

func close_field() -> void:
	await Session.drain_field_audio(self, field)
	field.queue_free()
	for i in 4: await process_frame

func run() -> void:
	await enter()
	var cache = field.fuel_salvage
	field.actor.global_position = cache.SITE + Vector3.RIGHT * 1.42
	field.actor.rotation.y = -PI/2.
	for i in 21: await physics_frame
	check("A solid anticipation begins before any debit", cache.working and cache.tool.visible and cache.supply == 10)
	field.hero_model.hide()
	for i in 8: await physics_frame
	check("Hidden lead cancels the pry without changing source or cargo", not cache.working and not cache.tool.visible and cache.supply == 10 and field.inventory.carried.fuel == 0)
	field.hero_model.show()
	for i in 60:
		await physics_frame
		if cache.supply == 9: break
	var token: String = "fuel-%d" % field.drop_id
	check("A real contact commits one loose can together with donor stock", cache.supply == 9 and field.drops.has(token) and not field.inventory.collected.has(token))
	field.set_physics_process(false)
	await close_field()
	await enter(false)
	cache = field.fuel_salvage
	check("Cold scene restores one uncollected token and nine remaining", cache.supply == 9 and field.drops.has(token) and field.drops[token].kind == "fuel")
	field.set_physics_process(true)
	for i in 16: await physics_frame
	check("Restored loose item crosses once into the ordinary pack", field.inventory.collected.get(token) == "fuel" and field.inventory.carried.fuel == 1 and not field.drops.has(token))
	var reader := Ledger.new()
	check("External journal client can open the actual current save", reader.configure(field.inventory.configured_costs))
	var second := Save.new()
	check("Independent writer validates the file and earns one other unit", second.configure(OS.get_cmdline_user_args()) and second.load_into(reader) == OK and reader.collect("custody-other-writer","coal") and second.commit(reader) == OK)
	var prior: int = cache.supply
	var prior_events: int = field.events.filter(func(row): return row.event=="pry_fuel").size()
	for i in 65:
		await physics_frame
		if field.persist_blocked: break
	check("An out-of-date writer cannot debit the donor or emit a new receipt", field.persist_blocked and cache.supply == prior and field.events.filter(func(row): return row.event=="pry_fuel").size() == prior_events and not cache.tool.visible)
	check("A failed fuel debit preserves the earlier can without a duplicate", field.inventory.carried.fuel == 1 and field.inventory.collected.values().count("fuel") == 1 and field.drops.values().filter(func(row):return row.kind=="fuel").is_empty())
	var latest := Ledger.new()
	check("The winning journal remains intact", latest.configure(field.inventory.configured_costs) and second.load_into(latest) == OK and latest.carried.coal == 1 and latest.world_state.fuel_salvage.stock == prior)
	print("CUSTODY ", JSON.stringify(checks))
	await close_field()
	quit(int(checks.values().has(false)))
