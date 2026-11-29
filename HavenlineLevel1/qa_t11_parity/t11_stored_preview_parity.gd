extends SceneTree
## No production binding: this maps observed Level1 storage to a historical
## preview API. This diagnostic deliberately cannot buy or settle anything.
const Profile = preload("res://opening_save.gd")
const FieldSave = preload("res://field_save.gd")
const Scene = preload("res://field_opening.tscn")
const Framework = preload("res://qa_t11_parity/historical_world_transform.gd")
const CATALOG := "res://qa_t11_parity/historical_world_transform_recipes.json"
const PREVIEWER := "res://qa_t11_parity/historical_world_transform.gd"
const CATALOG_SHA := "8df501e4f9bc58719b04494288baf5824c2791255e87f9d022b177a281aa1029"
const PREVIEWER_SHA := "398e7c0d077eb3173f90f2b78f7028dc7da97f39e483ae0a1310bdf06bd32d1c"
const FIXTURE_SHA := "dba6a4d33356d15ff52997fb200730d0bd07cdf872ab7c993a72cc713745d88e"
const RECIPE := "framework_anchor_seed_to_foundation"
const TARGET := "parity-only-anchor"
const CANDIDATE := "ee5fe880c98ff830e9152e191f4b8c70c34e4014"
var checks: Dictionary = {}
var cases: Dictionary = {}

func _initialize() -> void:
	call_deferred("run")

func check(key: String, ok: bool) -> bool:
	checks[key] = ok
	return ok

func finish() -> void:
	var failed := checks.values().count(false)
	print("T11_STORED_PREVIEW_PARITY " + JSON.stringify({
		"candidate_revision": CANDIDATE,
		"check_count": checks.size(),
		"checks": checks,
		"cases": cases,
		"failed": failed,
		"passed": failed == 0,
		"fixture_save_sha256": FIXTURE_SHA,
		"scope": "historical recipe and read-only fixture preview; no shipping binding, debit, or authoritative receipt"
	}))
	quit(0 if failed == 0 else 1)

func totals(inventory) -> Dictionary:
	return {"wood": inventory.carried.wood + inventory.stored.wood,
			"stone": inventory.carried.stone + inventory.stored.stone}

func stored_projection(inventory) -> Dictionary:
	var counts := {}
	for id: String in Framework.RESOURCE_IDS:
		counts[id] = inventory.stored[id]
	return counts

func disk_state(dir: String) -> Dictionary:
	var state := {}
	for file: String in DirAccess.get_files_at(dir):
		state[file] = FileAccess.get_sha256(dir.path_join(file))
	return state

func preview_case(label: String, world, engine: Framework, dir: String, expected_total: Dictionary,
		expected_shortfalls: Dictionary, expected_pass: bool, repeat := 8) -> void:
	var before: Dictionary = world.inventory.snapshot()
	var layout: Dictionary = world.camp_layout.snapshot()
	var component := engine.export_component_state()
	var save_state := disk_state(dir)
	var journal: Dictionary = world.field_save.committed_state.duplicate(true)
	var revision: String = world.field_save.revision
	var got: Dictionary = engine.preview_transform(RECIPE, TARGET, stored_projection(world.inventory))
	var identical := true
	for _i: int in range(repeat):
		if got != engine.preview_transform(RECIPE, TARGET, stored_projection(world.inventory)):
			identical = false
	check(label + ": same combined wood/stone", totals(world.inventory) == expected_total)
	check(label + ": repeated preview stable", identical)
	check(label + ": exact eligibility, shortfalls and no mutation flag",
		got.get("passed") == expected_pass and got.get("shortfalls") == expected_shortfalls and got.get("mutated") == false
		and (("insufficient_resources" in got.get("errors", [])) == (not expected_pass)))
	check(label + ": inventory unchanged", world.inventory.snapshot() == before)
	check(label + ": layout unchanged", world.camp_layout.snapshot() == layout)
	check(label + ": no framework target, prepared-intent or receipt mutation",
		engine.export_component_state() == component and component.prepared.is_empty() and component.receipts.is_empty()
		and component.targets[TARGET].state == "seed" and component.targets[TARGET].revision == 0)
	check(label + ": no save, staging, or commit-journal mutation", disk_state(dir) == save_state
		and world.field_save.committed_state == journal and world.field_save.revision == revision)
	cases[label] = {"stored": stored_projection(world.inventory), "carried": world.inventory.carried.duplicate(),
		"combined": totals(world.inventory), "preview": got, "repeats": repeat + 1}

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var profile := Profile.new()
	if not check("only marked disposable profile accepted", profile.configure(args)):
		finish()
		return
	var dir: String = profile._dir
	if not check("exact synthetic fully paid save", FileAccess.get_sha256(dir.path_join(FieldSave.PRIMARY)) == FIXTURE_SHA):
		finish()
		return
	var disk_before := disk_state(dir)
	if not check("pinned historical scripts and catalogue bytes",
		FileAccess.get_sha256(CATALOG) == CATALOG_SHA and FileAccess.get_sha256(PREVIEWER) == PREVIEWER_SHA):
		finish()
		return
	var catalog = JSON.parse_string(FileAccess.get_file_as_string(CATALOG))
	var engine := Framework.new()
	if not check("historical catalogue marked nonshipping with exact recipe",
		catalog is Dictionary and catalog.get("prebuild_fixtures") == true
		and catalog.get("shipping_binding_required_after_t09") == true
		and engine.configure(catalog) and engine.recipes.has(RECIPE)):
		finish()
		return
	if not check("fresh seed target registered", engine.register_target(TARGET, "seed")):
		finish()
		return
	var world = Scene.instantiate()
	world.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(world)
	current_scene = world
	if not check("active scene loaded its native field script", world.has_method("_persist_world")):
		finish()
		return
	if not check("active Level1 cold boots paid camp in exact marked profile",
		not world.persist_blocked and world.camp_active and not world.field_save.native_profile
		and world.field_save.directory == dir and world.inventory.storage_open("wood")
		and world.inventory.storage_open("stone") and not world.field_save.revision.is_empty()):
		finish()
		return
	check("cold boot leaves synthetic fixture untouched", disk_state(dir) == disk_before)
	var inv = world.inventory
	var native_layout: Dictionary = world.camp_layout.snapshot()
	var journal_before: Dictionary = world.field_save.committed_state.duplicate(true)
	var recipe_costs: Dictionary = engine.recipes[RECIPE].normalized_costs
	if not check("test uses exactly the historical wood and stone bundle",
		recipe_costs.size() == 2 and recipe_costs.has("wood") and recipe_costs.has("stone")):
		finish()
		return
	var expected_total: Dictionary = recipe_costs.duplicate()
	# Seed this ephemeral comparison in the already-loaded inventory. Neither
	# this setup nor the subsequent real in-memory deposits are committed to disk.
	for kind: String in ["wood", "stone"]:
		inv.stored[kind] = 0
		inv.carried[kind] = expected_total[kind]
	preview_case("all_carried", world, engine, dir, expected_total, expected_total, false)
	var merged_counterexample := stored_projection(inv)
	for kind: String in ["wood", "stone"]:
		merged_counterexample[kind] += inv.carried[kind]
	check("negative control proves merged balances would incorrectly look eligible",
		engine.preview_transform(RECIPE, TARGET, merged_counterexample).get("passed") == true)
	check("real active inventory deposits wood in memory", inv.deposit("wood", expected_total.wood))
	preview_case("wood_deposited_stone_carried", world, engine, dir, expected_total, {"stone": expected_total.stone}, false)
	check("real active inventory deposits stone in memory", inv.deposit("stone", expected_total.stone))
	preview_case("both_deposited", world, engine, dir, expected_total, {}, true)
	check("final storage exact and no carried wood or stone",
		inv.stored.wood == expected_total.wood and inv.stored.stone == expected_total.stone
		and inv.carried.wood == 0 and inv.carried.stone == 0)
	check("entire run leaves paid layout, journal, and complete disposable directory unchanged",
		world.camp_layout.snapshot() == native_layout and world.field_save.committed_state == journal_before
		and disk_state(dir) == disk_before)
	root.remove_child(world)
	world.free()
	check("teardown leaves synthetic fixture and complete directory unchanged", disk_state(dir) == disk_before)
	finish()
