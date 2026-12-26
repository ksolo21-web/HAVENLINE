extends SceneTree
## Regression suite covering the 16 Razor Dec 23 audit fixes (P0/P1/P2).

const Scene = preload("res://field_opening.tscn")
const Store = preload("res://field_save.gd")
const Inventory = preload("res://field_inventory.gd")
const Profile = preload("res://opening_save.gd")
const Quality = preload("res://orbit_visual_quality.gd")
const Session = preload("res://tests/lifecycle_test_profile.gd")

var failures: Array[String] = []
var checks := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error("RAZOR_AUDIT_FAIL: " + label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	# Boot live field scene in isolated profile
	var game = Scene.instantiate()
	root.add_child(game)
	Session._prime_headless_models(game.get_instance_id())
	for i in 6: await physics_frame
	for i in 4: await process_frame

	# P0-2: Silent save wipe when primary save is missing -> automatic .bak recovery
	var dir_path := Session.make_directory()
	var s := Store.new()
	var args := PackedStringArray([Profile.FLAG + dir_path])
	check(s.configure(args), "P0-2: configure disposable profile")
	var inv := Inventory.new()
	check(inv.configure(game.inventory.configured_costs), "P0-2: configure inventory")
	check(inv.collect("tree#1", "wood"), "P0-2: collect wood receipt 1")
	check(s.commit(inv) == OK, "P0-2: commit initial save")
	check(inv.collect("tree#2", "wood"), "P0-2: collect wood receipt 2")
	check(s.commit(inv) == OK, "P0-2: commit second save to populate backup")
	var d := DirAccess.open(dir_path)
	check(d.file_exists(Store.PRIMARY) and d.file_exists(Store.BACKUP), "P0-2: both primary and backup exist")
	check(d.remove(Store.PRIMARY) == OK, "P0-2: delete primary save")
	var cold := Store.new()
	cold.configure(args)
	var recovered := Inventory.new()
	recovered.configure(game.inventory.configured_costs)
	check(cold.load_into(recovered) == OK and recovered.carried.wood == 1 and cold.recovery_outcome == "loaded-from-backup", "P0-2: missing primary recovers automatically from verified .bak")
	Session.remove_owned(dir_path)

	# P0-1: Fullscreen menus shield player from wolf damage & pause spawns
	game.opening_hud.camp_dock.toggle("Build")
	check(game.is_player_menu_shielded(), "P0-1: Build sheet shields player")
	var hp_before: int = game.player_hp
	game._player_hit(5, null)
	check(game.player_hp == hp_before, "P0-1: player takes 0 damage while Build sheet is open")
	game.opening_hud.camp_dock.dismiss()
	game.world_map.open_map()
	check(game.is_player_menu_shielded(), "P0-1: WorldMap shields player")
	game.world_map.close_map()

	# P0-1: motionless tutorial spawn is shielded from wolf damage and wave spawns.
	game.tutorial.learned_movement = false
	game.tutorial.active_step = "move"
	game.actor.global_position = game.tutorial.start_position
	game.tutorial.refresh()
	check(game.is_player_menu_shielded(), "P0-1: motionless tutorial spawn is shielded")
	var spawn_hp: int = game.player_hp
	game._player_hit(5, null)
	check(game.player_hp == spawn_hp, "P0-1: motionless tutorial spawn takes 0 wolf damage")
	var enemies_before: int = game.enemies.size()
	game.encounters.remaining = 0.0
	game.encounters.advance(1.0)
	check(game.enemies.size() == enemies_before, "P0-1: no ambient wolf wave spawned during motionless tutorial spawn")

	# P1-5: no harvest or standalone pine crown overlaps the survivor rescue spot.
	game.forest.refresh_camp(false)
	var rescue: Vector3 = game.survivor.RESCUE
	var crown_hits := 0
	for row in game.forest.records:
		var size: Vector2 = game.field_env.pine_shapes[row.variant]
		var at: Transform3D = row.transform
		var radius: float = (size.x + 0.18 * size.y) * at.basis.get_scale().abs().x
		var rescue_clear := maxf(3.8, radius + 2.1)
		if at.origin.distance_to(rescue) < rescue_clear and not row.get("occupied", false):
			crown_hits += 1
	var streamed := {}
	for row in game.forest.records:
		if is_instance_valid(row.live): streamed[row.live] = true
	for tree in game.trees:
		if tree == game.resource_tree or tree in game.field_env.seasonal_pines or streamed.has(tree): continue
		if not is_instance_valid(tree) or not tree.visible: continue
		var crown: Vector2 = tree.visual_dimensions()
		var rescue_clear := maxf(3.8, crown.x + 2.1)
		if tree.global_position.distance_to(rescue) < rescue_clear:
			crown_hits += 1
	check(crown_hits == 0, "P1-5: zero harvest or standalone pines within crown clearance of survivor.RESCUE")

	# P1-4 & P0-3: DirectionalLight3D shadow bias + SHADOW_ORTHOGONAL + non-self-shadowing snow
	check(Quality.FIELD_SHADOW_MODE == DirectionalLight3D.SHADOW_ORTHOGONAL, "P0-3/P1-4: field uses SHADOW_ORTHOGONAL")
	var snow_node: Node3D = game.get_node_or_null("SnowGround_NoPaintedPaths")
	if snow_node:
		var snow_mesh := snow_node.find_children("*", "MeshInstance3D", false, false)[0] as MeshInstance3D
		check(snow_mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "P1-4: snow ground does not self-shadow")
	check(game.get_node_or_null("SnowOuterSkirt") != null, "P1-9: outer snow skirt present")

	# P1-6: Locked plot wireframes hidden outside Build mode
	check(not game.field_env.locked_plots.visible, "P1-6: locked_plots wireframes hidden outside Build mode")

	# P1-5: Carry sled lifted & finished_goods parented to sled frame
	check(game.carry.rack.position.y >= 0.05, "P1-5: carry sled rack lifted above snow")
	check(game.carry.finished_goods.get_parent() == game.carry.frame, "P1-5: cash/finished_goods parented to sled frame")

	# P1-2: Skip tutorial hidden on Level 1 complete
	game.opening_hud.set_tutorial_prompt("Tap Continue to enter Level 2.", false, false)
	check(not game.opening_hud.tutorial_skip.visible, "P1-2: Skip tutorial hidden on Level 1 complete")

	# P1-1 r2: whenever Continue is visible, Skip stays hidden and the objective is the Level Complete copy.
	game.tutorial.active_step = "move"
	game.tutorial.learned_movement = false
	game.opening_hud.level_continue.text = "Continue to Level 2"
	game.opening_hud.level_continue.show()
	game.opening_hud.set_tutorial_prompt("Drag the movement stick to walk.", false, true)
	check(not game.opening_hud.tutorial_skip.visible, "P1-1: Skip tutorial hidden while level_continue is visible")
	game.tutorial.refresh()
	game._refresh_field()
	for i in 4:
		await process_frame
	check(not game.opening_hud.tutorial_skip.visible, "P1-1: Skip tutorial stays hidden after tutorial refresh")
	check(game.tutorial.active_step == "continue", "P1-1: tutorial step switches to continue while level_continue is visible")
	check(game.opening_hud.tutorial_prompt.text == "Tap Continue to enter Level 2.", "P1-1: tutorial prompt is the Level 1 complete prompt")
	check(game.opening_hud.objective_message.begins_with("Level 1 complete"), "P1-1: objective card shows Level 1 complete, not Learn the controls")
	game.opening_hud.level_continue.hide()

	# Round 3: offline sync toast must not sit under the Settings gear or the minimap.
	game.opening_hud.present_level_complete("Rewards will sync when the server is connected.", "", "", "Continue to Level 2", true)
	game.opening_hud.reflow()
	for i in 4:
		await process_frame
	var sync_rect: Rect2 = game.opening_hud.level_complete_panel.get_global_rect()
	check(game.opening_hud.level_complete_panel.visible, "R3: sync toast panel is visible")
	check(is_instance_valid(game.opening_hud.quality) and game.opening_hud.quality.visible, "R3: Settings gear is visible")
	var gear_rect: Rect2 = game.opening_hud.quality.get_global_rect()
	check(not sync_rect.intersects(gear_rect), "R3: sync toast does not intersect Settings gear")
	check(sync_rect.position.y >= gear_rect.end.y + 10.0 or sync_rect.end.x <= gear_rect.position.x - 12.0, "R3: sync toast clears Settings gear by >= 10 px below or >= 12 px left")
	var map_node: Node = game.opening_hud.get_node_or_null("WorldMap")
	if map_node == null:
		map_node = game.get_node_or_null("WorldMap")
	var mini: Control = map_node.get("mini") if map_node else null
	if is_instance_valid(mini) and mini.visible:
		check(not sync_rect.intersects(mini.get_global_rect()), "R3: sync toast does not intersect minimap")
	else:
		check(true, "R3: minimap not visible")
	game.opening_hud.present_level_complete("", "", "", "", false)
	game.opening_hud.level_continue.hide()

	# P2-1: Singular delivery pluralization
	game.inventory.settlement.rescued = true
	game.inventory.settlement.worker_deliveries = 1
	game.opening_hud.camp_dock.toggle("Survivors")
	check(game.opening_hud.camp_dock.subtitle.text.contains("1 delivery") and not game.opening_hud.camp_dock.subtitle.text.contains("1 deliveries"), "P2-1: singular 1 delivery")
	game.opening_hud.camp_dock.dismiss()

	# P2-2: No "build dev" subtitle & Audio control surfaced at top of Accessibility
	game.opening_hud.camp_dock.toggle("Accessibility")
	check(not game.opening_hud.camp_dock.subtitle.text.contains("build dev"), "P2-2: no build dev subtitle")
	check(game.opening_hud.camp_dock.commands.size() > 0 and game.opening_hud.camp_dock.commands[0][1] == "audio:cycle", "P2-2: Audio control surfaced at top of Accessibility")
	game.opening_hud.camp_dock.dismiss()

	# P2-4: Primary Camp menu exposes Store & unknown tab dismisses cleanly
	game.opening_hud.camp_dock.toggle("Camp")
	var has_store: bool = game.opening_hud.camp_dock.commands.any(func(c): return c[1] == "store")
	check(has_store, "P2-4: Camp primary menu exposes Store")
	game.opening_hud.camp_dock.dismiss()
	game.opening_hud.camp_dock.toggle("UnknownBogusTab")
	check(not game.opening_hud.camp_dock.sheet.visible and game.opening_hud.camp_dock.tab.is_empty(), "P2-4: unknown tab dismisses instead of showing empty Camp crew")

	# P2-3: Idle floating axe hidden at motionless tutorial spawn after boot settle
	game.simulation_time = 1.0
	game.tutorial.active_step = "move"
	game.tutorial.learned_movement = false
	game.actor.global_position = game.tutorial.start_position
	game.character_kit.show_tools()
	var axe_vis := false
	for slot in game.character_kit.slots:
		if slot.axe.visible or slot.pickaxe.visible: axe_vis = true
	check(not axe_vis, "P2-3: idle floating axe hidden at motionless tutorial spawn")

	game.flush_saves()
	await Session.drain_field_audio(self, game)
	print(JSON.stringify({"suite": "qa_razor_dec23_audit", "checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
