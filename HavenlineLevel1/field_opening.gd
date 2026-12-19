extends "res://field_orbit_scene.gd"

const Progress = preload("res://field_progression.gd")
## Survivor work pine (Meshy squat p2, authored 3.8 m wide x 4.61 m tall, scale 1.0). Height stays inside the locked 4.60-5.40 m live-tree range (qa_w1_world_scale) while the 3.8 m crown keeps the near-wall fall fixture valid (qa_forest_perimeter_safety).
const WORK_PINE_HEIGHT := 4.61
const OfferFloor = preload("res://field_offer_floor.gd")
const Inventory = preload("res://field_inventory.gd")
const Carry = preload("res://field_carry.gd")
const MiningResources = preload("res://mining_resources.gd")
const HarvestYields = preload("res://field_harvest_yields.gd")
const FieldArt = preload("res://field_art.gd")
const FieldEnvironment = preload("res://field_environment.gd")
const FieldEnemy = preload("res://field_enemy.gd")
const FieldAudio = preload("res://field_audio.gd")
var access: = preload("res://field_accessibility.gd").new()
const FieldSave = preload("res://field_save.gd")
const FieldTutorial = preload("res://field_tutorial.gd")
const SaveScheduler = FieldSave.SaveScheduler
const Tuning = preload("res://field_progression.gd")

const HEARTH_OFFER: = "center_hearth"
const UPGRADE_OFFER: = "orbit_upgrade"
const PICKUP_RADIUS: = 2.35
const Reach = preload("res://field_reach.gd")
# 0.10.8 (spec e.2): a resting thumb under this magnitude neither walks nor
# cancels an interaction (was 0.11 for walking, 0.0 for interactions).
const RUN_STICK_DEAD_ZONE: = preload("res://field_progression.gd").INTERACTION_STICK_DEAD_ZONE
const MAX_HP: = 10 * FieldEnemy.MAX_HEALTH
const RECOIL_SECONDS: = 0.38
const CAMP_HEAL_INTERVAL: = 1.0
const CAMP_HEAL_HP: = 3
const UPGRADE_GLINT = preload("res://assets/field_ui/upgrade_glint.svg")
var lakeshore
var river: = preload("res://field_river.gd").new()
var processors
var owl
signal pet_assist(pet_id:String, action:String)
const Pets := preload("res://pets/pet_service.gd")
var pets
var survivor
var counter
var settlement_loop
var camp_layout
var smokehouse
var previous_dry_position: = Vector3.INF
var world_landscape
var tracks
var depot: = preload("res://field_depot.gd").new()
var offer_floors: = {}
var campaign_pieces := {}
var campaign_art := {}
const AssetDelivery = preload("res://field_asset_delivery.gd")
var asset_delivery := AssetDelivery.new()
var campaign_art_waiting := {}
const CampCatalog := preload("res://field_camp_catalog.gd")
var campaign_layout_level := 0
var pending_plot_extent := 0
var showing_plot := false
var plot_purchase := preload("res://field_plot_purchase.gd").new()
var shore_dressing := Node3D.new()
var shore_dressing_level := 0
var shore_catch := preload("res://field_shore_catch.gd").new()

func gate_clear_span() -> float:
	return 2.12
var campaign_pending: Array = []
var exit_required: = {}
var inventory: = Inventory.new()
var carry: = Carry.new()
var field_env: = FieldEnvironment.new()
var sound: = FieldAudio.new()
var field_save: = FieldSave.new()
# 0.10.8: saves are coalesced and written on a worker thread.
var save_scheduler: = SaveScheduler.new()
var playground_reset_time: = 0.0
var enemy: FieldEnemy
var enemies: Array[FieldEnemy] = []
var trees: Array[Node3D] = []
var gather_impact_time := -INF
var fuel_salvage: = preload("res://field_fuel_salvage.gd").new()
var forest: = preload("res://field_forest.gd").new()
var trunk_cache: = {}
var drops: Dictionary = {}
var drop_id: = 0
var camp_heal_elapsed: = 0.0
var player_hp: = MAX_HP
var snow_truck: = preload("res://field_snow_truck.gd").new()
var player_invulnerability: = 0.0
var reset_time: = 0.0
var lifecycle: = preload("res://field_lifecycle.gd").new()
var encounters: = preload("res://field_encounters.gd").new()
var east_tower: Node3D
var defense_tower: = preload("res://field_defense_tower.gd").new()
var rocks: Array[Node3D] = []
# Streamed roots are stationary. Index their full contact footprint plus the
# largest equipped reach. Starter sources move with the camp and stay explicit.
const GATHER_CELL := 4.0
var rock_cells := {}
var tree_cells := {}
var gather_scan_count := 0

func _gather_cell(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / GATHER_CELL), floori(at.z / GATHER_CELL))

func _index_source(body: Node3D, cells: Dictionary) -> void:
	if not surfaces.has(body): return
	var part: MeshInstance3D = surfaces[body][0]
	var bounds: AABB = part.global_transform * Orbit.contact_bounds(part)
	bounds = bounds.grow(Orbit.RADIUS_DEPTH * Orbit.UPGRADED_RADIUS + 0.25)
	var first := _gather_cell(bounds.position)
	var last := _gather_cell(bounds.end)
	var occupied: Array[Vector2i] = []
	for x in range(first.x, last.x + 1):
		for z in range(first.y, last.y + 1):
			var cell := Vector2i(x,z)
			if not cells.has(cell): cells[cell] = []
			cells[cell].append(body)
			occupied.append(cell)
	body.set_meta(&"gather_cells", occupied)

func _unindex_source(body: Node3D, cells: Dictionary) -> void:
	for cell: Vector2i in body.get_meta(&"gather_cells", []):
		cells[cell].erase(body)
		if cells[cell].is_empty(): cells.erase(cell)

var events: Array[Dictionary] = []
var boot_raised_for_audio: Array[bool] = [false, false]
var first_physics: = true
var field_ready: = false
var runner_requested_motion: = false
var original_auto_quit: = true
var closing: = false
var camp_active: = false
var reveal_countdown: = -1.0
var boot_warmup: FieldArt.Warmup
var hud_refresh_pending := false
var field_refresh_pending := false
var hud_danger := false
var flash: ColorRect
var player_wardrobe = preload("res://field_player_wardrobe.gd").new()
var roster_action = preload("res://field_roster_action.gd").new()
var character_motion: = preload("res://field_character_motion.gd").new()
var context: = preload("res://field_context.gd").new()
var hero_model: Node3D
var last_good: Dictionary
var moving_gates: = {}
var hurt_time: = 0.0
var recoil_side: = 1.0
var impact_lean: = Vector2(1, 0)
var rescue_time: = 0.0
var simulation_time: = 0.0
var last_notice: = ""
var next_project: = ""
var current_music: = ""
var camp_entry_until: = -1.0
var world_map
var field_camera = preload("res://field_camera.gd").new()
var tutorial := FieldTutorial.new()

func follow_camera(dt: float) -> void :
	if world_map and world_map.expanded: return
	if field_ready and is_instance_valid(camera) and camera.current:
		field_camera.update(self, dt)
	else:
		super (dt)

func create_opening_hud() -> OpeningHUD:
	return preload("res://field_hud.gd").new()

func set_player_character(number: int) -> bool:
	var switched := number != player_character()
	if not field_ready or not player_wardrobe.choose(number): return false
	if switched: character_kit.rest()
	context.reset()
	fuel_salvage.cancel()
	roster_action.reset(self)
	character_motion.cancel()
	gait_motor.field_launch_enabled = true
	gait_motor.launch_remaining = 0.0
	survivor.sync_core_appearance()
	opening_hud.set_character_portrait(player_wardrobe.number)
	return true

func set_companion_character(enabled: bool) -> bool:
	if not field_ready or persist_blocked or player_character() == 1 or not survivor.can_defend(): return false
	var before: bool = player_wardrobe.companion_selected
	if enabled and not survivor.set_core_appearance(true): return false
	if not player_wardrobe.choose_companion(enabled):
		survivor.set_core_appearance(before)
		return false
	survivor.sync_core_appearance()
	return true

func player_character() -> int:
	return player_wardrobe.number

func move_actor(input: Vector2, dt: float) -> float:

	if field_ready and input.is_zero_approx() and touch_id < 0 and opening_hud.camp_dock.tab.is_empty():
		input = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
		if input.is_zero_approx():
			for pad in Input.get_connected_joypads():
				var stick: = Vector2(Input.get_joy_axis(pad, JOY_AXIS_LEFT_X), Input.get_joy_axis(pad, JOY_AXIS_LEFT_Y))
				if stick.length_squared() > 0.18 * 0.18:
					input = stick.limit_length()
					break
	if camp_layout and camp_layout.active: input = Vector2.ZERO
	if world_map and (world_map.expanded or not world_map.allows_keyboard_movement()): input = Vector2.ZERO
	if field_ready and (opening_hud.camp_dock.tab == "Accessibility" or opening_hud.camp_dock.sound_settings_open() or opening_hud.camp_dock.planning_open()): input = Vector2.ZERO
	if snow_truck.mounted:
		snow_truck.drive(input, dt)
		return 0.0
	runner_requested_motion = input.length_squared() > RUN_STICK_DEAD_ZONE * RUN_STICK_DEAD_ZONE
	var heading: = input.normalized() if runner_requested_motion else Vector2.ZERO
	if field_env and field_env.perimeter_stage > 0:
		var right: = camera.global_basis.x
		var near: = right.cross(Vector3.UP)
		var wish: = right * heading.x + near * heading.y
		for gate in gates:
			wish = gate.passage_heading(actor.global_position, wish)
		encounters.prepare_gate_passage()
		heading = Vector2(wish.dot(right), wish.dot(near))
	if depot and depot.house and depot.house.tier > 0 and heading.length_squared() > 0.0001 and actor is CharacterBody3D:
		var local: Vector3 = depot.house.to_local(actor.global_position)
		if absf(local.x) < 0.9 and local.z >= -0.42 and local.z <= 2.55:
			var right_axis: Vector3 = camera.global_basis.x
			var near_axis: Vector3 = right_axis.cross(Vector3.UP)
			var step: Vector3 = right_axis * heading.x + near_axis * heading.y
			if step.length_squared() > 0.0001 and (actor as CharacterBody3D).test_move(actor.global_transform, step.normalized() * 1.2):
				heading = heading.limit_length(0.25)
	var carried_units: = 0
	for count: int in inventory.carried.values():
		carried_units += count
	return gait_motor.step(self, heading, dt, smoothstep(0.0, 12.0, float(carried_units)))

# A kinematic recovery query after a discontinuity can visit the 6,386-face
# starter bank even when the new capsule and its entire motion miss the bank.
# Keep the exact triangle test for nearby banks and for slides/recovery.
var bank_motion := PhysicsTestMotionParameters3D.new()

func _slide_field_actor() -> void:
	var capsule := actor_collider.shape as CapsuleShape3D
	if not capsule or actor.get_slide_collision_count() or rocks.is_empty():
		actor.move_and_slide()
		return
	var dt := actor.get_physics_process_delta_time() if Engine.is_in_physics_frame() else actor.get_process_delta_time()
	var extent := Vector3(capsule.radius, capsule.height * .5, capsule.radius)
	var start: AABB = actor_collider.global_transform * AABB(-extent, extent * 2.)
	var motion: Vector3 = actor.velocity * dt
	var path := start.merge(AABB(start.position + motion, start.size)).grow(actor.safe_margin + .01)
	var distant: Array[PhysicsBody3D] = []
	var ids: Array[RID] = []
	for rock in rocks:
		var bank: StaticBody3D = rock.bank_body
		if not bank or bank.collision_layer == 0: continue
		var surface: MeshInstance3D = rock._mesh
		if path.intersects(surface.global_transform * surface.mesh.get_aabb()): continue
		distant.append(bank)
		ids.append(bank.get_rid())
	if not distant.is_empty():
		bank_motion.from = actor.global_transform
		bank_motion.motion = motion
		bank_motion.margin = actor.safe_margin
		bank_motion.recovery_as_collision = true
		bank_motion.exclude_bodies = ids
		# A wall, moving body or recovery can redirect the capsule beyond the
		# linear bounds. In that case use the unfiltered original solver.
		if not PhysicsServer3D.body_test_motion(actor.get_rid(), bank_motion):
			var existing := actor.get_collision_exceptions()
			for bank in distant:
				if not existing.has(bank): actor.add_collision_exception_with(bank)
			actor.move_and_slide()
			for bank in distant:
				if not existing.has(bank): actor.remove_collision_exception_with(bank)
			return
	actor.move_and_slide()

const CAPTURE_FLAG := "--l1-capture"

static func capture_run_requires_save(args: PackedStringArray, write_movie_path: String) -> bool:
	return CAPTURE_FLAG in args or not write_movie_path.is_empty()

const DevicePrefs = preload("res://settings/field_settings.gd")

func _ready() -> void :
	DevicePrefs.boot()
	inventory.l2_tender_presented = _l2_tender_presented
	gait_motor.slide_body = _slide_field_actor
	graphics.field_presets = true
	super ()
	character_kit.locomotion.use_field_run()
	gait_motor.use_field_run()
	lifecycle.world = self
	encounters.setup(self)
	access.load_preferences()
	_apply_hud_scale()
	if not inventory.configure(Progress.Levels.campaign_offers()):
		push_error("Invalid campaign offer ledger")
		return
	persist_requested = true
	if not field_save.configure(OS.get_cmdline_user_args()):
		persist_blocked = true
		persist_error = "Field save directory unavailable."
		# Capture / movie runs must not silently continue with an unwritable save
		# (the error would otherwise only show up as the HUD objective text).
		# Normal player builds keep the behaviour above.
		if capture_run_requires_save(OS.get_cmdline_user_args(), Engine.get_write_movie_path()):
			push_error("Capture run aborted: Field save directory unavailable (user:// is not writable).")
			get_tree().quit(3)
			return
	else:
		save_scheduler.configure(field_save)
		var result: = field_save.load_into(inventory)
		persist_blocked = result != OK and result != ERR_FILE_NOT_FOUND
		if field_save.playground_reset: playground_reset_time = Progress.PLAYGROUND_RESET_NOTICE_SECONDS
		field_save.flush_pending = flush_saves
		if persist_blocked:
			persist_error = "Field profile could not be read."
	for marker: Node3D in wood_visuals.values():
		marker.hide()
	wood_stock_view.hide()
	purchase_pad_view.hide()
	add_child(field_env)
	field_env.install(self)
	add_child(river)
	river.install(self, field_env.snow)
	tracks = preload("res://field_snow_tracks.gd").new()
	add_child(tracks)
	tracks.configure( func(pos: Vector3): return not field_env.is_inside_camp(pos))
	tracks.register_actor(actor, "human", 1.0, player_wardrobe.boot_contacts)
	add_child(carry)
	carry.setup(inventory, actor, FieldArt.take, opening_hud.objective, opening_hud.quality)
	carry.product_shelf_position = func(kind: String) -> Vector3:
		return settlement_loop.conveyors.shelf_position(kind)
	carry.travel_clear = Callable(field_env, "travel_clear")
	add_child(depot)
	depot.install(self)
	carry.define_receiver(HEARTH_OFFER, field_env.buy_anchor)
	for id in inventory.costs:
		if id == HEARTH_OFFER or id in Progress.STORAGE or not Progress.POSITIONS.has(id): continue
		var anchor: Vector2 = Progress.POSITIONS[id]
		var at: = Vector3(anchor.x, 0, anchor.y)
		var floor_mark: = OfferFloor.new()
		field_env.add_child(floor_mark)
		floor_mark.install(field_env, id, at)
		offer_floors[id] = floor_mark
		carry.define_receiver(id, floor_mark)
	carry.inventory_changed.connect(_inventory_changed)
	carry.purchase_completed.connect(_finish_player_purchase)
	carry.unit_landed.connect(_landed)
	carry.raw_landed.connect(_raw_landed)
	add_child(sound)
	flash = ColorRect.new()
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.color = Color(0.47, 0.085, 0.07, 0.0)
	opening_hud.get_parent().add_child(flash)
	hero_model = character_kit.locomotion.tree.get_parent()
	character_motion.bind(actor, hero_model, gait_motor)
	_disable_worn_shadow(hero_model)
	_disable_worn_shadow(carry.rack)
	last_good = inventory.snapshot()
	add_child(fuel_salvage)
	fuel_salvage.install(self)
	lifecycle.register("starter-wood", "wood", resource_tree)
	lifecycle.register("starter-stone", "stone", resource_rock)
	field_env.perimeter_changed.connect(_site_starter_quarry)
	rocks.append(resource_rock)
	_configure_stem(resource_tree)
	trees.append(resource_tree)

	var starter_pine := _add_pine(Vector2(-6.47, 9.12), 0, "pine@-5000,9300")
	starter_pine.set_meta(&"camp_harvest_home", 9.12)
	for pos: Vector2 in [Vector2(-8.6, 8.5), Vector2(-8.4, 12), Vector2(-5.4, 13.5), Vector2(-11.3, 6.3), Vector2(-10.8, 10.4), Vector2(-8.9, 15), Vector2(-12.5, 13.1)]:
		var pine := _add_pine(pos)
		if pos.y >= 8.5: pine.set_meta(&"camp_harvest_home", pos.y)
	add_child(defense_tower)
	defense_tower.setup(self)
	_apply_hearth(inventory.complete(HEARTH_OFFER), false)
	shore_catch.install(self)
	add_child(shore_catch)
	# An inventory-only cloud packet may contain store, pet and mission receipts before
	# the first lifecycle snapshot exists.
	var sections := int(inventory.world_state.has("missions")) + int(inventory.world_state.has(Inventory.STORE_KEY)) + int(inventory.world_state.has(Pets.KEY))
	var has_lifecycle := inventory.world_state.size() > sections
	if not has_lifecycle:
		encounters.launch(false)
	elif not lifecycle.restore(inventory.world_state):
		persist_blocked = true
		persist_error = "Saved world state could not be restored."

	depot.refresh(camp_active)

	settlement_loop = preload("res://field_settlement_loop.gd").new()
	add_child(settlement_loop)
	settlement_loop.install(self)
	plot_purchase.install(self)
	camp_layout = preload("res://field_camp_layout.gd").new()
	camp_layout.install(self)
	# Validate recovered moves against the same authored core pads that a
	# live preview uses, not the provisional placements created at boot.
	_sync_core_pads(int(inventory.settlement.level))
	if not camp_layout.restore(inventory.world_state.get("layout", {}), inventory.world_state.get("previous_kitchen_site")):
		persist_blocked = true
		persist_error = "Saved camp layout could not be restored."
	elif has_lifecycle:


		lifecycle._restore_actor(inventory.world_state.get("player"), int(inventory.world_state.version))
		if camp_active:
			settlement_loop.conveyors.refresh_paths()
			var aisles = settlement_loop.conveyors.network.aisles
			if aisles:
				actor.global_position = aisles.resume_position(actor.global_position, float(layout.actor_radius))
			else:
				_clear_paid_machine_site()
			camera.global_position = actor.global_position + camera_follow_offset
			tracks.reset_actor(actor)
	# Authored/saved placement moves both depot pads. Arm the cold-visit
	# safeguard only after pads and the recovered actor feet are in place.
	if has_lifecycle and not persist_blocked:
		if depot.on_upgrade_print(actor.position) or depot.on_upgrade_side(actor.position):
			depot.pause_purchase(actor.position, depot.upgrade_mark)
		elif depot.house.tier == 0 and depot.at_apron(actor.position):
			depot.pause_purchase(actor.position, depot.apron)
	previous_dry_position = actor.position
	field_ready = true
	pets = Pets.new(inventory,self)
	pets.sync()
	opening_hud.set_reduced_motion(access.values.reduced_motion)
	preload("res://mining_break.gd").dust_enabled = not access.values.reduced_motion
	add_child(snow_truck)
	snow_truck.install(self)
	field_env.perimeter_changed.connect(camp_layout.place_vehicle_offers)
	camp_layout.layout_changed.connect(camp_layout.place_vehicle_offers)
	camp_layout.place_vehicle_offers()
	for id: String in CampCatalog.plan(10).projects:
		campaign_pending.append_array(Progress.Levels.purchase_keys(id))
	for entry: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://assets/station_kit/catalog.json")).items:
		campaign_art[entry.id] = entry.asset
	asset_delivery.available(AssetDelivery.EXPANDED_CAMP, AssetDelivery.CAMP_PROBE)
	camp_layout.layout_changed.connect(_rebuild_campaign_pads)
	_rebuild_campaign_pads()
	_sync_shore_dressing()
	_sync_play_camera()
	settlement_loop.sync_second_survivor()
	player_wardrobe.setup(self)
	survivor.sync_core_appearance()
	gait_motor.field_launch_enabled = true
	opening_hud.set_character_portrait(player_wardrobe.number)
	var home_compass: = preload("res://field_navigation.gd").new()
	opening_hud.add_child(home_compass)
	home_compass.install(self, opening_hud)
	world_map = preload("res://field_world_map.gd").new()
	opening_hud.add_child(world_map)
	world_map.install(self, opening_hud)
	opening_hud.apply_aurora(access.appearance)
	opening_hud.reflow()
	original_auto_quit = get_tree().auto_accept_quit
	get_tree().auto_accept_quit = false
	get_window().close_requested.connect(_close_field)
	get_viewport().size_changed.connect(_release_field_gestures)
	forest.install.call_deferred(self)
	character_kit.set_count(inventory.equipped_axes())
	_refresh_field()
	add_child(tutorial)
	tutorial.install(self)
	world_landscape = load("res://world_landscape.gd").new()
	add_child(world_landscape)
	world_landscape.install.call_deferred(self)
	# 0.10.8: compile materials and prime the drop pool during the boot frames.
	boot_warmup = FieldArt.Warmup.new()
	add_child(boot_warmup)
	boot_warmup.install(self)
	if "--playtest-frame-trace" in OS.get_cmdline_user_args():
		add_child(preload("res://field_playtest_trace.gd").new())
	_apply_crowd_ranges.call_deferred()
	if inventory.settlement.level >= 11: load("res://store/field_jobs.gd").arrive(self)
	# Scene reloads and level transitions are not a new launch.
	if not get_tree().has_meta("store_launch_checked"):
		get_tree().set_meta("store_launch_checked",true)
		if inventory.settlement.level > 5 and get_meta("away_report",{}).is_empty():
			_check_launch_offer.call_deferred(field_save.revision)

func _check_launch_offer(opening_revision: String) -> void:
	# A cold reader must see the exact published checkpoint. Wait until
	# scene setup completes, and never interrupt a transaction already begun.
	if closing or is_queued_for_deletion() or not field_ready: return
	if field_save.revision != opening_revision or save_scheduler.dirty or save_scheduler.busy(): return
	load("res://store/menu.gd").at_open(self)

func _notification(what: int) -> void :
	if not field_ready or closing:
		return
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and world_map and access.appearance == "System":
		_refresh_appearance()
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and world_map and world_map.expanded:

		world_map.close_map.call_deferred()
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		_release_field_gestures()
	if what == NOTIFICATION_APPLICATION_RESUMED and field_ready and inventory.settlement.level >= 11: load("res://store/field_jobs.gd").arrive(self)
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST]:
		if field_ready and inventory.settlement.level >= 11: load("res://store/field_jobs.gd").depart(self)
	if what == NOTIFICATION_APPLICATION_PAUSED:
		pets.interrupt()
		_persist_world()
		flush_saves()
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_persist_world()
		flush_saves()

func _release_field_gestures() -> void :

	clear_touch()
	settlement_loop.finger = -1
	snow_truck.held_buttons.clear()
	opening_hud.camp_dock.finger = -2
	if world_map: world_map.cancel_gestures()
	var notice: Control = encounters.raids.sites.notice
	if is_instance_valid(notice): notice.repair_finger = -1

func _close_field() -> void :
	if closing: return
	closing = true
	_persist_world()
	flush_saves()
	set_physics_process(false)
	sound.stop_playback()

	var release_at: = Time.get_ticks_msec() + 240
	while Time.get_ticks_msec() < release_at:
		await get_tree().process_frame
	if is_inside_tree(): get_tree().quit()

func _exit_tree() -> void :
	if save_scheduler.busy() or save_scheduler.dirty: flush_saves()
	FieldArt.drain_pool()
	FieldArt.Warmup.resident.clear()
	FieldArt.Warmup.variants.clear()
	if field_ready:
		get_tree().auto_accept_quit = original_auto_quit


func load_opening_profile(_args: PackedStringArray) -> void :
	pass

func _add_pine(at: Vector2, variant: = 0, source_id: = "", scene: PackedScene = null,
		height := 0.0, yaw := 0.0, trunk_scale := ResourceTreeScript.TREE_SCALE) -> ResourceTreeScript:
	var tree: = ResourceTreeScript.new()
	tree.name = "HarvestPine"
	tree.position = Vector3(at.x, 0, at.y)
	tree.rotation.y = yaw
	add_child(tree, true)
	if source_id.is_empty(): source_id = "pine@%d,%d" % [roundi(at.x * 1000), roundi(at.y * 1000)]
	if height <= 0.0: height = ResourceTreeScript.height_at(hash(source_id))
	if source_id == "survivor-work-pine":
		tree.build(preload("res://assets/reference_forest/forester_work_pine_meshy_p2_final.glb"), true, WORK_PINE_HEIGHT, false)
		tree.fall_reach = 3.56
	else:
		tree.build(scene if scene else CONIFERS[variant], true, height, false)
	_configure_stem(tree)
	var trunk := tree.orbit_trunk_surface(trunk_scale)
	if not trunk.is_empty(): surfaces[tree] = trunk
	trees.append(tree)
	_index_source(tree, tree_cells)
	lifecycle.register(source_id, "wood", tree)
	return tree

func retire_tree(tree: ResourceTreeScript, animate: bool) -> void :
	if tree.phase in ["falling", "ready_to_credit"]:
		_credit_tree(tree)
	lifecycle.loaded.erase(tree.get_meta("field_source_id", ""))
	_unindex_source(tree, tree_cells)
	trees.erase(tree)
	surfaces.erase(tree)
	if animate and tree.visible and tree._pivot.visible:
		var thaw: = tree.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		thaw.tween_property(tree, "scale", Vector3.ONE * 0.015, 0.31)
		thaw.tween_callback(tree.queue_free)
	else:
		tree.queue_free()

func is_source_available(id: String) -> bool:
	return not lifecycle.cooling.has(id)

func make_mineral_model(kind: String) -> Node3D:
	var scene: PackedScene = SNOW_STONE if kind == "stone" else load(FieldArt.PATHS[kind])
	var mount: = Node3D.new()
	var model: = scene.instantiate() as Node3D
	mount.add_child(model)
	mount.scale = Vector3.ONE * MiningResources.bank_scale(kind)
	var part: = mount.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	part.position.y = - part.mesh.get_aabb().position.y
	return mount

func add_resource_source(id: String, kind: String, at: Vector2, variant: = 0, pine_scene: PackedScene = null,
		pine_height := 0.0, pine_yaw := 0.0, pine_trunk_scale := ResourceTreeScript.TREE_SCALE) -> Node3D:
	if is_instance_valid(lifecycle.loaded.get(id)): return lifecycle.loaded[id]
	if kind == "wood":
		return _add_pine(at, clampi(variant, 0, CONIFERS.size() - 1), id, pine_scene, pine_height, pine_yaw, pine_trunk_scale)
	if kind not in MiningResources.KINDS or id.is_empty(): return null
	var rock: = ResourceRockScript.new()
	rock.name = "Harvest" + kind.capitalize()
	rock.position = Vector3(at.x, 0, at.y)
	add_child(rock, true)
	var mount: = make_mineral_model(kind)
	rock.add_child(mount)
	var part: = mount.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	rock._mesh = part
	if not trunk_cache.has(part.mesh): trunk_cache[part.mesh] = part.mesh.generate_triangle_mesh()
	rock.attach_bank_body()
	surfaces[rock] = [part, trunk_cache[part.mesh]]
	rocks.append(rock)
	_index_source(rock, rock_cells)
	lifecycle.register(id, kind, rock)
	return rock

func unload_resource_source(id: String) -> void :
	var node = lifecycle.loaded.get(id)
	if not is_instance_valid(node) or node == resource_tree or node == resource_rock: return
	if node in trees:
		retire_tree(node, false)
	else:
		lifecycle.loaded.erase(id)
		_unindex_source(node, rock_cells)
		rocks.erase(node)
		surfaces.erase(node)
		node.queue_free()

func _configure_stem(tree: ResourceTreeScript) -> void :
	tree.regrows = false
	tree.fall_away = true
	tree.safe_fall = Callable(field_env, "tree_fall_direction")
	for marker in tree._marks:
		marker.queue_free()
	tree._marks.clear()

func _input(event: InputEvent) -> void :
	if persist_blocked or (field_ready and (opening_hud.camp_dock.sound_settings_open() or opening_hud.camp_dock.planning_open())): return
	if world_map and world_map.handle(event):
		get_viewport().set_input_as_handled()
		return
	if world_map and world_map.expanded:

		if not (event is InputEventKey and event.keycode in [KEY_TAB, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]):
			get_viewport().set_input_as_handled()
		return
	if tutorial.is_inside_tree() and tutorial.handle_touch(event):
		get_viewport().set_input_as_handled()
		return
	if field_ready and opening_hud.camp_dock.tab == "Accessibility":
		if opening_hud.camp_dock.handle(event) or event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventMouse or event is InputEventKey:
			get_viewport().set_input_as_handled()
			return
	if field_ready and snow_truck.handle_input(event):
		get_viewport().set_input_as_handled()
		return
	if field_ready and opening_hud.camp_dock.handle(event):
		get_viewport().set_input_as_handled()
		return
	if field_ready:
		var notice: Control = encounters.raids.sites.notice
		if is_instance_valid(notice) and notice.handle_touch(event):
			get_viewport().set_input_as_handled()
			return
	if field_ready and camp_layout.handle_input(event):
		get_viewport().set_input_as_handled()
		return
	if field_ready and settlement_loop.handle_input(event):
		get_viewport().set_input_as_handled()
		return
	super (event)
	if event is InputEventScreenDrag and event.index == touch_id and touch_now == event.position:
		touch_now = touch_origin + DevicePrefs.stick_delta(event.position - touch_origin)

func _site_starter_quarry() -> void :


	if field_env.perimeter_stage > 0:
		resource_rock.position = Vector3(-2.3, 0.0, field_env.wood_a_position().y + 4.45)

func selected_tool() -> String:
	return "axe"

func swirl_candidates() -> Variant:
	# C1 gathers at the authored strike marker. Only hostiles can accept a
	# separate orbit hit. reachable() still checks this field's registration.
	if player_character() == 1: return get_tree().get_nodes_in_group(&"swirl_hostiles")
	return super()

func orbit_can_contact(body: Node3D) -> bool:
	if player_character() == 1 and (body is ResourceTreeScript or body is ResourceRockScript):
		return false
	if roster_action.enabled(self):
		return player_character() == 6 and body == context.field_targets.get(context.selected()) and not body is FieldEnemy
	return character_kit.equipped == "axe"

func _step_character(dt: float, speed: float) -> void :
	character_kit.axe_ground_pass = orbit_permitted_at(actor.global_position) and quarry_in_reach()
	super (dt, speed)
	_step_gather_stroke(dt)
	# The orbit keeps the axe contact that mining and door clearance were
	# tuned for. The visible mesh follows the gather target.
	var gathering: Node3D = character_motion.gather_target
	character_kit.display_tool = "pickaxe" if is_instance_valid(gathering) and gathering is ResourceRockScript else "axe"
	character_kit.show_tools()

func _gather_surface(body: Node3D) -> Vector3:
	if not reachable(body): return Vector3.INF
	var part: MeshInstance3D = surfaces[body][0]
	var mesh: TriangleMesh = surfaces[body][1]
	var at := actor.global_position
	var center := part.to_global(Orbit.contact_bounds(part).get_center())
	var heading := (center - at).slide(Vector3.UP).normalized()
	if heading.is_zero_approx(): heading = actor.global_basis.z.slide(Vector3.UP).normalized()
	var height: float = 0.28 if body is ResourceRockScript else character_kit.desired_height()
	var point: Vector3 = character_kit.gather_surface(part, mesh, at + Vector3.UP * height, heading)
	if not point.is_finite() or not field_env.travel_clear(at, point): return Vector3.INF
	return point

func _step_gather_stroke(dt: float) -> void:
	gather_scan_count = 0
	var motion = character_motion
	var enabled: bool = field_ready and player_character() == 1 and character_kit.active and hurt_time <= 0.0 and not persist_blocked
	if not enabled:
		if motion.action in [&"chop", &"mine"]: motion.cancel()
		return
	if motion.gather_target != null:
		if not is_instance_valid(motion.gather_target):
			motion.cancel()
		elif not motion.has_contact and not reachable(motion.gather_target):
			motion.cancel()
		else:
			motion.advance_gather(dt, _land_gather_stroke)
		return
	if not motion.action.is_empty(): return
	var closest: Node3D
	var near := INF
	var contact := Vector3.INF
	var cell := _gather_cell(actor.global_position)
	for mineral in [true, false]:
		var cells := rock_cells if mineral else tree_cells
		var group: Array = cells.get(cell, [])
		for i in range(-1, group.size()):
			var body: Node3D = group[i] if i >= 0 else (resource_rock if mineral else resource_tree)
			gather_scan_count += 1
			if body.cooldown > 0.0: continue
			var distance := actor.global_position.distance_squared_to(body.global_position)
			if distance >= near: continue
			var point := _gather_surface(body)
			if not point.is_finite(): continue
			near = distance
			contact = point
			closest = body
		# A reachable quarry is the active low tool pass. Give it the
		# stroke before considering the nearby pine at waist height.
		if closest: break
	if closest:
		motion.begin_gather(&"chop" if closest is ResourceTreeScript else &"mine", closest, contact)
		motion.advance_gather(dt, _land_gather_stroke)

func _land_gather_stroke(body: Node3D) -> Vector3:
	var at := _gather_surface(body)
	var strength := Progress.axe_strike_strength(inventory.equipped_axes())
	if not at.is_finite() or not _verified_resource_contact(body, actor.global_position, at, strength):
		return Vector3.INF
	# Retain the accepted point and travel used by the source's chip and
	# recoil effects, just as the orbit path does for a swept contact.
	character_kit.hit_position = at
	character_kit.hit_travel = body.global_position - actor.global_position
	_record_swirl_contact(body)
	gather_impact_time = simulation_time
	return at

func quarry_in_reach() -> bool:
	var local: Array = rock_cells.get(_gather_cell(actor.global_position), [])
	for i in range(-1, local.size()):
		var rock: Node3D = local[i] if i >= 0 else resource_rock
		if not reachable(rock): continue
		var part: MeshInstance3D = surfaces[rock][0]
		var bounds: AABB = part.global_transform * part.mesh.get_aabb()
		var nearest: Vector3 = actor.global_position.clamp(bounds.position, bounds.end)
		if field_env.travel_clear(actor.global_position, nearest):
			return true
	return false

func accept_contact(body: Node3D) -> bool:
	if not field_ready or persist_blocked or reset_time > 0:
		return false
	if character_kit.equipped != "axe": return false
	var impact: = body.global_position
	if surfaces.has(body) and character_kit.hit_geometry == surfaces[body][0] and character_kit.hit_position.is_finite():
		impact = character_kit.hit_position
	var landed: = false
	var axes: int = inventory.equipped_axes()
	var strength := Progress.axe_strike_strength(axes)
	if body in trees:
		tree_input_sequence += 1
		var geometry: MeshInstance3D = surfaces[body][0]
		var matched: bool = character_kit.hit_geometry == geometry
		var travel: Vector3 = character_kit.hit_travel if matched else Vector3.ZERO
		var at: Vector3 = character_kit.hit_position if matched else Vector3.INF
		character_kit.hit_geometry = null
		landed = body.strike(ResourceTreeScript.TREE_ID, tree_input_sequence, actor.global_position, body.global_position - actor.global_position, travel, at, matched, strength)
	elif body in rocks:
		rock_input_sequence += 1
		landed = body.strike(ResourceRockScript.ROCK_ID, rock_input_sequence, actor.global_position, body.global_position - actor.global_position, character_kit.hit_geometry == surfaces[body][0], strength)
	elif body is FieldEnemy:
		landed = body.take_swirl_hit(character_kit.turn_id, Progress.axe_hit_damage(axes))
	else:
		landed = super (body)
	if not landed:
		return false
	if body in trees or body in rocks:
		_record_resource_contact(body, impact)
		present_character_contact(&"chop" if body in trees else &"mine", impact, true)
	else:
		_event("player_attack", body.global_position)
		_event("hit", body.global_position)
		present_character_contact(&"attack_contact", body.global_position)
	return true

func _record_resource_contact(body: Node3D, at: Vector3, into_truck: = false) -> void :
	body.set_meta(context.LAST_GATHER_HIT, simulation_time)
	lifecycle.record_strike(body)
	if body in trees:
		_event("impact_wood", at, "", body)
	else:
		var kind: String = body.get_meta("resource_kind")
		_event("impact_" + kind, at, "", body)
		if body.phase == "mined": lifecycle.finish_harvest(body, Vector3.INF if into_truck else actor.global_position, into_truck)

func _verified_resource_contact(body: Node3D, origin: Vector3, hit: Vector3, strength: int = 1, into_truck: = false) -> bool:
	if not field_ready or persist_blocked or reset_time > 0.0: return false
	if body in trees:
		tree_input_sequence = maxi(tree_input_sequence, int(body.last_sequence)) + 1
		if not body.strike(ResourceTreeScript.TREE_ID, tree_input_sequence, origin, Vector3.ZERO, body.position - origin, hit, true, strength): return false
	elif body in rocks:
		rock_input_sequence = maxi(rock_input_sequence, int(body.last_sequence)) + 1
		if not body.strike(ResourceRockScript.ROCK_ID, rock_input_sequence, origin, Vector3.ZERO, true, strength): return false
	else:
		return false
	_record_resource_contact(body, hit, into_truck)
	return true

func roster_resource_contact(body: Node3D, origin: Vector3, hit: Vector3) -> bool:
	return player_character() == 5 and roster_action.available(self) and _verified_resource_contact(body, origin, hit)

func truck_contact(body: Node3D, origin: Vector3, hit: Vector3) -> bool:
	if not snow_truck.mounted or persist_blocked: return false
	if body in trees or body in rocks:
		if not _verified_resource_contact(body, origin, hit, Tuning.TRUCK_RESOURCE_STRENGTH, true): return false
		# 0.10.8: a tree felled by the blades credits its wood to the truck
		# bed when it lands (see _credit_tree), the same as rocks' stone.
		if body in trees and body.phase in ["falling", "ready_to_credit"]: body.set_meta(TRUCK_FELLED_META, true)
		return true
	if body is FieldEnemy and body in enemies and body.receive_hit(snow_truck.BLADE_DAMAGE, origin):
		_event("player_attack", hit)
		return true
	return false

func step_tree(dt: float) -> void :
	tree_button.hide()
	if persist_blocked or not field_ready: return
	for rock in rocks:
		rock.set_meta("orbit_reach", character_kit.maximum_radius())
		if rock != resource_rock: rock.advance(dt)
	for tree in trees:
		tree.set_meta("orbit_reach", character_kit.maximum_radius())
		tree.advance(dt, actor.position, float(layout.actor_radius))
		if tree.phase == "ready_to_credit":
			_credit_tree(tree)

const TRUCK_FELLED_META: = "truck_felled"
func _credit_tree(tree: ResourceTreeScript) -> void :
	var truck_felled: bool = tree.get_meta(TRUCK_FELLED_META, false)
	tree.remove_meta(TRUCK_FELLED_META)
	# Dismounted or wrecked by now: the wood drops on the ground as before
	# (vehicle_collect also refuses a wrecked truck).
	if truck_felled and snow_truck.mounted:
		lifecycle.finish_harvest(tree, Vector3.INF, true)
	else:
		lifecycle.finish_harvest(tree)

func _checkpoint_lifecycle() -> void :
	if field_ready and persist_requested and not persist_blocked and has_method("_persist_world"):
		call("_persist_world")

func _collect_wood_source(_source: String) -> bool:
	return false

func fund_opening_receiver(_receiver_id: Variant = null, _material_id: Variant = null) -> bool:
	return false

func _make_drops(kind: String, origin: Vector3, amount: int, announce: = true, collector: = Vector3.INF) -> Array[String]:
	var width: = float(FieldArt.GROUND_WIDTHS[kind])
	var spread: = maxf(0.48, width * 0.98) if amount > 1 else 0.48
	if amount > 5:
		spread = maxf(spread, width * 0.9 / (2.0 * sin(PI / amount)))
	var landing_center: = origin
	if collector.is_finite():


		var travel: = (collector - origin).slide(Vector3.UP)
		var pickup_room: = maxf(0.0, PICKUP_RADIUS - spread - 0.15 - 0.08)
		if travel.length() > pickup_room:
			landing_center += travel - travel.normalized() * pickup_room
	var tokens: Array[String] = []
	for i in amount:
		drop_id += 1
		var token: = "%s-%d" % [kind, drop_id]
		while inventory.collected.has(token) or drops.has(token):
			drop_id += 1
			token = "%s-%d" % [kind, drop_id]
		var angle: = float(i) * TAU / amount + 0.7
		var end: = landing_center + Vector3(cos(angle), 0, sin(angle)) * (spread + 0.15 * float(i % 2))
		_place_drop(token, kind, origin + Vector3.UP * 0.29, end, angle * 0.75, 0)
		tokens.append(token)
	if announce: _event("drop_" + kind, origin)
	return tokens

func loose_clearance(kind: String) -> float:


	var width: float = FieldArt.GROUND_WIDTHS[kind]
	var dimensions: AABB = FieldArt.source_bounds.get(kind, AABB(Vector3.ZERO, Vector3.ONE))
	var plan: = Vector2(dimensions.size.x, dimensions.size.z)
	return maxf(width * 0.5 * plan.length() / maxf(plan.x, plan.y), float(carry.WIDTH[kind]) * 0.38) + 0.012

func _place_drop(token: String, kind: String, start: Vector3, end: Vector3, yaw: float, age: float) -> void :
	if drops.has(token) or inventory.collected.has(token): return
	var item: = FieldArt.take(kind, FieldArt.GROUND_WIDTHS[kind])
	if not item: return
	var radius: = loose_clearance(kind)
	start = field_env.safe_drop_origin(start, radius)
	end = field_env.clip_travel(start, end, radius)
	add_child(item)
	item.position = start
	item.rotation.y = yaw
	drops[token] = {"mesh": item, "kind": kind, "at": end, "from": start, "age": age, "wall_revision": field_env.wall_revision}

func _remove_drop(token: String) -> void :
	if not drops.has(token): return
	var item: Node3D = drops[token].mesh
	if is_instance_valid(item): FieldArt.give(item)
	drops.erase(token)

func _step_drops(dt: float) -> void :
	var nearby: Array[Dictionary] = []
	for token: String in drops.keys():
		var drop: Dictionary = drops[token]
		var was_airborne: bool = drop.age < 0.3
		drop.age += dt
		if drop.age >= lifecycle.DROP_LIFETIME_SECONDS:
			_remove_drop(token)
			continue
		var t: = clampf(float(drop.age) / 0.3, 0.0, 1.0)
		var unit: Node3D = drop.mesh
		if t >= 1.0 and drop.wall_revision != field_env.wall_revision:
			drop.at = field_env.safe_drop_origin(drop.at, loose_clearance(drop.kind))
		drop.wall_revision = field_env.wall_revision
		var next: = (drop.from as Vector3).lerp(drop.at, t) + Vector3.UP * 0.3 * sin(t * PI)
		if t < 1.0 and not field_env.travel_clear(unit.position, next, loose_clearance(drop.kind)):
			drop.from = field_env.safe_drop_origin(unit.position, loose_clearance(drop.kind))
			drop.at = Vector3(drop.from.x, 0.0, drop.from.z)
			next = drop.at
		if unit.position != next: unit.position = next
		if was_airborne and t >= 1.0 and drop.kind == "crude_oil":
			_event("drop_crude_oil", unit.global_position, "drop_fuel")
		if t < 1.0 or reset_time > 0.0 or float(drop.age) < 0.3 + float(drop.get("rest", 0.0)): continue
		var distance: = snow_truck.pickup_distance_squared(unit.position) if snow_truck.mounted else actor.position.distance_squared_to(unit.position)
		var pickup_limit: = 1.05 if snow_truck.mounted else PICKUP_RADIUS
		if distance > pickup_limit * pickup_limit:
			drop.erase("refused_since")
			continue
		if not snow_truck.mounted and simulation_time < float(drop.get("retry_at", -1.0)) and drop.get("refused", []) == _pickup_state(drop.kind): continue
		if field_env.travel_clear(actor.position, unit.position, 0.06):
			nearby.append({"token": token, "kind": drop.kind, "at": unit.position, "yaw": unit.global_rotation.y})
		elif not snow_truck.mounted:
			_refuse_pickup(drop)
	if nearby.is_empty(): return
	if snow_truck.mounted:
		snow_truck.collect_drops(nearby)
		return
	var claimed: = carry.pickup_nearby(nearby)
	for item: Dictionary in nearby:
		if not claimed.has(item.token) and drops.has(item.token):
			_refuse_pickup(drops[item.token], item.get("refusal", ""))
	if claimed.is_empty(): return


	carry.inventory_changed.emit()
	for token: String in claimed:
		if inventory.collected.has(token): _remove_drop(token)

## 0.10.9 perf: a resting drop inside pickup range that the player cannot take
## (wall or gate leaf between it and the pack, or no free flight) used to run
## two segment-vs-walls tests every physics frame for as long as it lay there
## (~30 us per drop per frame; 90 such drops cost ~1.5-4 ms a frame). Retry it
## as soon as anything the answer depends on changes (player position or
## facing, walls/gates, flights, carried counts, truck mount), and at the
## latest after PICKUP_RETRY_SECONDS.
const PICKUP_RETRY_SECONDS: = 0.25
func _pickup_state(kind: String) -> Array:
	return [actor.global_transform, field_env.wall_revision, carry.flights.size(), int(inventory.carried.get(kind, 0)), carry.cooldown > 0.0]

const PICKUP_REFUSAL_TEXT := {
	"wall": "Can't reach that - walk around the fence",
	"flight": "Hands full - wait a moment",
}
var next_pickup_caption := 0.0
var last_flight_landing := -1

func _refuse_pickup(drop: Dictionary, reason := "wall") -> void :
	drop.refused = _pickup_state(drop.kind)
	drop.retry_at = simulation_time + PICKUP_RETRY_SECONDS
	if reason.is_empty():
		drop.erase("refused_since")
		drop.erase("refusal")
		return
	if not drop.has("refused_since") or drop.get("refusal") != reason:
		drop.refused_since = simulation_time
		drop.refusal = reason
	if not access.values.captions or simulation_time - float(drop.refused_since) <= 1.0 or simulation_time < next_pickup_caption: return
	if last_flight_landing == Engine.get_physics_frames(): return
	for flight in carry.flights:
		if (1.0 - float(flight.t)) * float(flight.duration) <= get_physics_process_delta_time(): return
	opening_hud.show_event_caption(PICKUP_REFUSAL_TEXT[reason])
	next_pickup_caption = simulation_time + 8.0

func _wolf_defeated(at: Vector3, wolf: FieldEnemy) -> void :
	_event("defeat", at)
	_event("meat", at)
	var species := wolf.pressure_type if not wolf.pressure_type.is_empty() else ("alpha_wolf" if wolf.is_boss else "wolf")
	if inventory.campaign:
		inventory.mission_book().discover(species)
	if species in Inventory.Missions.catalog.elites:
		inventory.mission_event("elite")
	if wolf.is_boss:
		_event("boss_defeat", at)
	_make_drops("meat", at, HarvestYields.ALPHA_WOLF if wolf.is_boss else HarvestYields.WOLF)
	_checkpoint_lifecycle()

func _combat_number(at: Vector3, message: String, color: Color, target: Node3D = null, lane_side: = 1.0) -> void :
	var number: = Label3D.new()
	number.name = "CombatFeedback"
	number.text = message
	number.font_size = 47
	number.pixel_size = 0.009
	number.outline_size = 10
	number.modulate = color
	number.outline_modulate = Color("#19232e")
	number.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	number.no_depth_test = true
	add_child(number)
	if target:


		var group: = StringName("wolf_feedback_%d" % target.get_instance_id())
		var peers: = get_tree().get_nodes_in_group(group)
		var right: = camera.global_basis.x.normalized()
		var width: = maxf(0.85, number.get_aabb().size.x + 0.14)
		var lane: = 0
		var offset: = 0.0
		var occupied: Array[float] = []
		for peer: Label3D in peers:
			occupied.append((peer.global_position - at).dot(right))
		while _feedback_lane_occupied(occupied, offset, width):
			lane += 1
			offset = ceilf(lane * 0.5) * width * lane_side * (1.0 if lane % 2 else -1.0)
		at += right * offset
		number.add_to_group(group)
	number.position = at
	var tween: = number.create_tween().set_parallel(true)
	if not access.values.reduced_motion:
		tween.tween_property(number, "position", at + Vector3.UP * 0.6, 0.56).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(number, "modulate:a", 0.0, 0.27).set_delay(0.29)
	tween.tween_property(number, "outline_modulate:a", 0.0, 0.27).set_delay(0.29)
	tween.chain().tween_callback(number.queue_free)

func _feedback_lane_occupied(centers: Array[float], offset: float, width: float) -> bool:
	for center: float in centers:
		if absf(center - offset) < width - 0.001:
			return true
	return false

func _wolf_damage_feedback(amount: int, wolf: FieldEnemy) -> void :
	var at: = wolf.global_position + Vector3.UP * (2.04 * wolf.size_factor())
	var shift: = 0.0
	if owl and owl.contact_target == wolf:


		var contact_side: float = (owl.global_position - wolf.global_position).dot(camera.global_basis.x)
		shift = (0.69 if contact_side <= 0.0 else - 0.69) * wolf.size_factor()
		wolf.clear_owl_strike_from_health_bar(shift)
	elif wolf.health_bar:

		shift = wolf.health_bar.offset.x * wolf.health_bar.pixel_size
	at += camera.global_basis.x.normalized() * shift
	_combat_number(at, "−%d" % amount, Color("#ffebaf"), wolf, -1.0 if shift < 0.0 else 1.0)

func _player_hit(amount: int, attacker: Node3D = null) -> void :
	if amount <= 0 or player_invulnerability > 0.0 or reset_time > 0 or persist_blocked: return
	if field_env.is_inside_camp(actor.position):
		if not is_instance_valid(attacker) or not encounters.has_method("allows_inside_contact") or not encounters.allows_inside_contact(attacker, actor.global_position): return
	if snow_truck.mounted:
		snow_truck.receive_damage(amount)
		return
	var loss: = mini(player_hp, amount)
	character_motion.cancel()
	player_hp -= loss
	camp_heal_elapsed = 0.0
	impact_lean = Vector2(1, 0)
	if is_instance_valid(attacker):
		var away: = actor.global_position - attacker.global_position
		var local_away: = actor.global_basis.inverse() * away
		if local_away.length_squared() > 0.0001:
			impact_lean = Vector2(local_away.x, local_away.z).normalized()
	recoil_side = signf(impact_lean.x) if absf(impact_lean.x) > 0.01 else 1.0
	_combat_number(actor.position + Vector3.UP * 2.16, "−%d" % loss, Color("#ff8469"))
	opening_hud.set_health(player_hp, MAX_HP)
	hurt_time = RECOIL_SECONDS
	player_invulnerability = 1.0
	flash.color.a = 0.0 if access.values.reduced_motion else 0.33
	_event("player_hurt", actor.position)
	if player_hp == 0:
		settlement_loop.cancel_cooking()
		_event("player_fall", actor.position)
		reset_time = 1.05
		character_kit.rest()
	_checkpoint_lifecycle()
	_refresh_field()

func step_technical_gates(dt: float) -> void :
	if pending_plot_extent > 0 and _plot_presentation_safe() and not settlement_loop.ready():
		_commit_plot_extent()
		_refresh_field()
	var helper: = Vector3.INF
	if survivor and survivor.can_defend():
		helper = survivor.actor.global_position
	var bystanders: Array[Vector4] = []
	for wolf in enemies:
		if wolf.active and wolf.hp > 0:
			var feet: Vector3 = wolf.global_position
			bystanders.append(Vector4(feet.x, feet.y, feet.z, 0.39 * wolf.size_factor()))
	nearest_gate = null

	gate_button.hide()
	for gate in gates:
		var previous: = gate.angle
		var bird: = Vector3.INF
		if is_instance_valid(owl) and owl.gate_request == gate: bird = owl.global_position
		var side_feet := bystanders
		if gate.gate_id == "gate-west-civilian":
			# Customers follow the analytic leaf sweep. Keep the same solid
			# geometry during queue-only swings, and publish platform motion
			# whenever a physics-driven actor is near the opening.
			const CONTACT_RADIUS_SQUARED := 16.0
			var center: Vector3 = gate.global_position
			var physical_near := center.distance_squared_to(actor.global_position) <= CONTACT_RADIUS_SQUARED
			physical_near = physical_near or center.distance_squared_to(helper) <= CONTACT_RADIUS_SQUARED
			if is_instance_valid(snow_truck.body) and snow_truck.body.collision_layer != 0:
				physical_near = physical_near or center.distance_squared_to(snow_truck.body.global_position) <= CONTACT_RADIUS_SQUARED
			for feet: Vector4 in bystanders:
				physical_near = physical_near or center.distance_squared_to(Vector3(feet.x,feet.y,feet.z)) <= CONTACT_RADIUS_SQUARED
			gate.set_passive_leaf_motion(not physical_near)
			side_feet = counter.gate_visitors()
			if not side_feet.is_empty():
				var guest: Vector4 = side_feet[0]
				for feet: Vector4 in side_feet:
					if Vector3(feet.x, feet.y, feet.z).distance_squared_to(gate.global_position) < Vector3(guest.x, guest.y, guest.z).distance_squared_to(gate.global_position):
						guest = feet
				bird = Vector3(guest.x, guest.y, guest.z)
		gate.advance_automatic(dt, actor.global_position, float(layout.actor_radius), helper, side_feet, bird)
		if gate.interaction_in_range(actor.global_position):
			nearest_gate = gate
		if not field_ready or is_equal_approx(gate.angle, previous): continue
		if not moving_gates.has(gate):
			moving_gates[gate] = true
			_event("gate", gate.position)
		if is_equal_approx(gate.angle, PI / 2 if gate.target_open else 0.0):
			moving_gates.erase(gate)
			_event("gate_latch", gate.position)

func toggle_nearest_gate() -> void :


	pass

func _process(_dt: float) -> void:
	if closing: return
	if field_refresh_pending: _refresh_field()
	if hud_refresh_pending:
		hud_refresh_pending = false
		_refresh_hud_field(hud_danger)

func _physics_process(dt: float) -> void :
	playground_reset_time = maxf(0.0, playground_reset_time - dt)
	if not field_ready: return
	if not campaign_art_waiting.is_empty() and asset_delivery.available(AssetDelivery.EXPANDED_CAMP, AssetDelivery.CAMP_PROBE):
		for id: String in campaign_art_waiting.keys():
			campaign_art_waiting.erase(id)
			campaign_pieces.erase(id)
			_present_paid_project(id)
		_publish_l2_tender()
	character_motion.clear_pose()
	fuel_salvage.clear_pose()
	gait_motor.clear_hit_pose(hero_model)
	simulation_time += dt
	_service_saves()
	if reset_time > 0: settlement_loop.check_completion()
	settlement_loop.completion.advance(dt)
	_check_egress(dt)
	if not persist_blocked: lifecycle.advance(dt)
	forest.advance(dt, true)
	var last_turn: int = character_kit.turn_id
	if reset_time > 0:
		character_motion.cancel()
		camp_entry_until = -1.0
		opening_hud.set_camp_entry(false)
		fuel_salvage.cancel()
		context.reset()
		roster_action.reset(self)
		if owl: owl.advance(dt)
		if not persist_blocked: settlement_loop.advance_unattended(dt, true)
		var fall: = smoothstep(0.0, 0.44, 1.05 - reset_time)
		hero_model.rotation.z = - recoil_side * 1.43 * fall
		hero_model.rotation.x = - 0.2 * fall
		flash.color.a = 0.0 if access.values.reduced_motion else move_toward(flash.color.a, 0.09, dt * 0.52)
		reset_time = maxf(0.0, reset_time - dt)
		actor.velocity = Vector3.ZERO
		clear_touch()
		if reset_time <= 0:
			actor.position = lifecycle.safe_start()
			hero_model.rotation = Vector3(0, hero_model.rotation.y, 0)
			rescue_time = 0.32
			hurt_time = 0
			if tracks: tracks.reset_actor(actor)
			camera.position = actor.position + camera_follow_offset
			player_hp = MAX_HP
			player_invulnerability = 2.0
			for wolf in enemies:
				if wolf.hp > 0 and wolf.get("raid_member") != true:
					var hp_before: int = wolf.hp
					wolf.reset_encounter()
					wolf.hp = hp_before
					wolf._refresh_health()
					if tracks: tracks.reset_actor(wolf)
			_event("reset", actor.position)
			_combat_number(actor.position + Vector3.UP * 2.16, "+%d HP" % MAX_HP, Color("#83f4b1"))
			_refresh_field()
			_checkpoint_lifecycle()
		return
	var pre_move: Vector3 = actor.global_position
	previous_dry_position = pre_move
	var previous_tool: String = character_kit.equipped
	super (dt)
	if persist_blocked:
		roster_action.reset(self)
		return
	if not previous_tool.is_empty() and previous_tool != character_kit.equipped and character_kit.equipped in ["axe", "pickaxe"]:
		_event("equip_" + character_kit.equipped, actor.position)
	hurt_time = maxf(0.0, hurt_time - dt)
	rescue_time = maxf(0.0, rescue_time - dt)
	var hit_fraction: = hurt_time / RECOIL_SECONDS
	var recoil: = smoothstep(0, 0.15, 1.0 - hit_fraction) * smoothstep(0, 0.88, hit_fraction)
	if not access.values.reduced_motion:
		gait_motor.apply_hit_pose(hero_model, impact_lean.y * 0.3 * recoil + 0.18 * smoothstep(0, 0.32, rescue_time), - impact_lean.x * 0.33 * recoil)
	roster_action.advance(self, dt)
	player_wardrobe.update_pose(dt)
	if character_kit.active and character_kit.turn_id != last_turn and not first_physics:
		_event("swing", actor.position)
	first_physics = false
	var inside: bool = field_env.is_inside_camp(actor.global_position)
	if inside and not field_env.is_inside_camp(pre_move):
		camp_entry_until = simulation_time + 2.4
	if not inside: camp_entry_until = -1.0
	opening_hud.set_camp_entry(inside and simulation_time < camp_entry_until)
	_advance_camp_heal(dt)
	if persist_blocked: return
	_step_foot_audio(inside)
	player_invulnerability = maxf(0.0, player_invulnerability - dt)
	flash.color.a = maxf(0.0, flash.color.a - dt * 0.6)
	snow_truck.step(dt)
	var danger: = encounters.advance(dt)
	if reset_time > 0.0: return
	if field_env.camp_layout_level >= 11 and not east_tower:
		east_tower = preload("res://field_defense_tower.gd").new()
		add_child(east_tower)
		east_tower.setup(self)
		var site := CampCatalog.point(CampCatalog.slot(field_env.camp_plan(), "defense.tower_east_free").xz)
		east_tower.position = Vector3(site.x, 0, site.y)
	if east_tower:
		east_tower.advance(dt, field_env.camp_layout_level >= 11 and not showing_plot)
	defense_tower.advance(dt, inventory.complete("watchtower") and not showing_plot and pending_plot_extent == 0)
	_step_drops(dt)
	if reveal_countdown >= 0:
		reveal_countdown -= dt
		if reveal_countdown <= 0:
			reveal_countdown = -1.0
			_apply_hearth(true, true)
			_event("reveal", Vector3.ZERO)
	settlement_loop.advance(dt, true)
	depot.advance_refinery(dt)
	if not fuel_salvage.advance(dt): _step_character_motion(dt)
	sound.set_hearth_proximity(clampf(1.0 - actor.global_position.distance_to(field_env.hearth_footprint.global_position) / 7.0, 0.0, 1.0) if camp_active else 0.0)
	var music: = "camp" if inside else ("threat" if danger else "field")
	if current_music != music:
		current_music = music
		sound.set_music_state(music)
	# The hint, counter and threat labels only need the latest tick before
	# display. Keep them out of movement, encounter and production timing.
	hud_danger = danger
	hud_refresh_pending = true

func present_character_contact(action: StringName, target: Vector3, new_strike := false) -> void :
	# Damage and transfer receipts may share a simulation tick. The committed
	# gather strike owns the contact pose that frame.
	if gather_impact_time == simulation_time: return
	if player_wardrobe.number == 1 and not snow_truck.mounted and reset_time <= 0.0 and not persist_blocked:
		character_motion.contact(action, target, new_strike)

func _step_character_motion(dt: float) -> void :
	if gather_impact_time == simulation_time:
		character_motion.advance(dt, gait_motor.last_travel_speed, false)
		return
	if player_wardrobe.number != 1 or snow_truck.mounted or hurt_time > 0.0 or persist_blocked:
		character_motion.cancel()
		return
	var transferring: = false
	var selected: = context.selected()
	for flight: Dictionary in carry.flights:
		if flight.from != carry.HAND: continue
		var dest: String = flight.to
		var selected_transfer: = selected == "pad:" + dest or selected == dest
		var finishing_transfer: = character_motion.transfer and character_motion.transfer_destination == dest and not runner_requested_motion
		if not selected_transfer and not finishing_transfer: continue
		var at: Vector3 = carry._place(dest, flight.kind, int(flight.index))
		var gesture: StringName = character_motion.action if finishing_transfer else (&"build" if context.descriptor.kind == "build" else &"deposit")


		if character_motion.action in [&"", gesture]:
			character_motion.aim(gesture, at, dest, carry.gesture_window(flight), carry.clock)
		transferring = true
		break
	character_motion.advance(dt, gait_motor.last_travel_speed, transferring)

func is_camp_healing() -> bool:
	return player_hp > 0 and player_hp < MAX_HP and reset_time <= 0.0 and not persist_blocked and not closing and field_env.hearth_fire.fired and field_env.is_inside_camp(actor.global_position)

func _advance_camp_heal(dt: float) -> void :
	if not is_camp_healing():
		camp_heal_elapsed = 0.0
		return
	camp_heal_elapsed += dt
	var intervals: = floori((camp_heal_elapsed + 1e-07) / CAMP_HEAL_INTERVAL)
	if intervals == 0: return
	var award: = mini(intervals * CAMP_HEAL_HP, MAX_HP - player_hp)
	player_hp += award
	camp_heal_elapsed = 0.0 if player_hp == MAX_HP else maxf(0.0, camp_heal_elapsed - intervals * CAMP_HEAL_INTERVAL)
	_checkpoint_lifecycle()
	if persist_blocked:
		player_hp -= award
		camp_heal_elapsed = 0.0
		opening_hud.set_health(player_hp, MAX_HP)
		return
	opening_hud.set_health(player_hp, MAX_HP)
	field_env.hearth_fire.restore_warmth()
	_combat_number(actor.position + Vector3.UP * 2.16, "Hearth  +%d HP" % award, Color("#baf48b"))
	_record_field_event("camp_heal", actor.position)

func _step_foot_audio(inside: bool) -> void :
	if snow_truck.mounted: return


	if actor.velocity.slide(Vector3.UP).length() < 0.025 and gait_motor.special not in ["brake", "pivot"]:
		boot_raised_for_audio.fill(false)
		return
	var soles: PackedVector3Array = player_wardrobe.boot_contacts()
	for side in soles.size():
		var clearance: = soles[side].y - actor.global_position.y
		if clearance > 0.045:
			boot_raised_for_audio[side] = true
		elif boot_raised_for_audio[side] and clearance <= 0.006:
			boot_raised_for_audio[side] = false
			_event("step_camp" if inside else "step_snow", soles[side])



func _disable_worn_shadow(part: Node) -> void :
	if part is GeometryInstance3D:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not part.child_entered_tree.is_connected(_disable_worn_shadow):
		part.child_entered_tree.connect(_disable_worn_shadow)
	for child in part.get_children():
		_disable_worn_shadow(child)

func _apply_hud_scale() -> void :
	var scale_factor: = 1.15 if access.values.large_ui else 1.0
	if not is_equal_approx(get_window().content_scale_factor, scale_factor):
		get_window().content_scale_factor = scale_factor

func _refresh_appearance() -> void :
	opening_hud.apply_aurora(access.appearance)

func change_appearance() -> bool:
	if access.cycle_appearance() != OK: return false
	_refresh_appearance()
	return true

func change_accessibility(key: String) -> bool:
	if access.toggle(key) != OK: return false
	_apply_hud_scale()
	opening_hud.set_reduced_motion(access.values.reduced_motion)
	preload("res://mining_break.gd").dust_enabled = not access.values.reduced_motion
	if access.values.reduced_motion: flash.color.a = 0.0
	if not access.values.captions: opening_hud.hide_event_caption()
	opening_hud.reflow()
	return true

func _event(id: String, at: Vector3, audio_id: = "", source: Node3D = null) -> void :
	_record_field_event(id, at, source)
	if access.values.captions and access.CAPTIONS.has(id):
		opening_hud.show_event_caption(access.CAPTIONS[id])
	sound.set_listener_position(actor.global_position)
	sound.emit_event(id if audio_id.is_empty() else audio_id, at)

func _record_field_event(id: String, at: Vector3, source: Node3D = null) -> void :
	var record: = {"event": id, "t": snappedf(simulation_time, 0.001), "x": snappedf(at.x, 0.01), "z": snappedf(at.z, 0.01)}
	if source != null:
		record["source_id"] = String(source.get_meta("field_source_id"))
	events.append(record)
	if events.size() > 1024: events.pop_front()

func _raw_landed(kind: String, destination: String, bundles: int, sequence: int) -> void :
	if persist_blocked: return
	if destination == carry.HAND: opening_hud.show_pack_landing(kind, bundles)
	elif destination == carry.STOCK:
		depot.record_delivery(kind, bundles, sequence)
		if field_ready: _refresh_hud_field(opening_hud.nearby_threat)

func _landed(kind: String, dest: String) -> void :
	last_flight_landing = Engine.get_physics_frames()
	if persist_blocked: return
	match dest:
		"carry":
			var pending: = false
			for flight in carry.flights:
				if flight.to == "carry": pending = true
			_event("pickup_partial" if pending else "pickup_full", actor.position)
			if not pending: _event("carry", actor.position)
		"storage":
			_event("deposit_" + kind, depot.bins[kind].global_position, "deposit_fuel" if kind == "crude_oil" else "")
			present_character_contact(&"deposit", depot.apron.global_position)
		_:
			var at: Vector3 = carry.receivers[dest].global_position
			var spend_sound: String = {"planks": "wood", "blocks": "stone", "fuel": "stone", "rubber": "stone"}.get(kind, kind)
			_event("spend_" + spend_sound, at)


			if inventory.complete(dest):
				return
			if character_motion.action == &"build" and character_motion.transfer and character_motion.transfer_destination == dest:
				return
			present_character_contact(&"deposit", at)

func _persist_world() -> void :
	if not field_ready or persist_blocked: return
	_inventory_changed()

func _inventory_changed() -> void :
	if settlement_loop: settlement_loop.sync_second_survivor()
	if field_ready and not persist_blocked:
		if not snow_truck.mounted: _clear_paid_machine_site()
		if snow_truck.initialized and snow_truck.owned():
			var truck_state: = snow_truck.state()
			if not truck_state.is_empty() and truck_state.purchases == 0: snow_truck.set_purchased()
			snow_truck.record_position()
		if inventory.stored.crude_oil == 0: inventory.settlement.refinery.seconds = 0.0
	if persist_requested and not persist_blocked:
		# Prefer correctness over coalescing: if a concurrent writer already
		# published a newer journal, block and roll back immediately so a
		# pending ground pickup stays on the ground (qa_ground_sweep).
		if field_save.disk_revision_changed():
			_save_outcome({"result": ERR_BUSY})
		else:
			# Mark dirty only while the field is ticking. _service_saves()
			# starts at most one worker commit per MIN_INTERVAL_MSEC.
			# Official suites disable physics and then read the journal
			# immediately (qa_player_carry_capacity's compressed slot), so
			# flush now when that loop is off. Pause/close still flush.
			save_scheduler.request()
			if not is_physics_processing():
				flush_saves()
	# Parcel landings may arrive together. Render one field refresh with
	# their latest balances, while purchases still install synchronously.
	if is_physics_processing():
		field_refresh_pending = true
	else:
		_refresh_field()

func _apply_crowd_ranges() -> void :
	for group: Array in [rocks, trees]:
		for node in group:
			if is_instance_valid(node): FieldArt.Warmup.apply_crowd_range(node)

func _capture_save() -> Dictionary:
	if field_ready:
		var companions = inventory.world_state.get(Pets.KEY)
		var tutorial_finished: bool = inventory.world_state.get(FieldTutorial.FINISHED_KEY, false) == true
		var seen: Dictionary = inventory.world_state.get("level_complete_seen", {})
		var gem_plots: Dictionary = inventory.world_state.get(Inventory.GEM_PLOTS, {})
		var pending_key: String = settlement_loop.completion.PENDING_REWARDS
		var pending_rewards: Variant = inventory.world_state.get(pending_key, {})
		var shop: Dictionary = inventory.world_state.get(Inventory.STORE_KEY,{})
		var missions: Dictionary = inventory.world_state.get("missions", {})
		var works: Dictionary = inventory.world_state.get("world_01_works",{})
		inventory.world_state = lifecycle.snapshot()
		if not works.is_empty(): inventory.world_state["world_01_works"] = works
		if not shop.is_empty(): inventory.world_state[Inventory.STORE_KEY] = shop
		if not missions.is_empty(): inventory.world_state["missions"] = missions
		if not seen.is_empty(): inventory.world_state.level_complete_seen = seen
		if tutorial_finished: inventory.world_state[FieldTutorial.FINISHED_KEY] = true
		if companions is Dictionary: inventory.world_state[Pets.KEY] = companions
		if not gem_plots.is_empty(): inventory.world_state[Inventory.GEM_PLOTS] = gem_plots
		if pending_rewards is Dictionary and not pending_rewards.is_empty(): inventory.world_state[pending_key] = pending_rewards
	# snapshot() already owns its dictionaries and arrays. Copying the
	# entire receipt history again here delays the landing physics frame.
	var state := inventory.snapshot()
	if settlement_loop and settlement_loop.completion.save_level > 0:
		var ordinal: int = settlement_loop.completion.save_level
		state.settlement = settlement_loop.next_journal(ordinal)
		if ordinal == 11 and inventory.settlement.level == 10:
			state.world["world_01_works"] = load("res://levels/world_orders.gd").admission()
		if ordinal == 50 and inventory.settlement.level == 50:
			state.world.world_01_works.finished = true
		if ordinal == 3: state.world[FieldTutorial.FINISHED_KEY] = true
	return {"costs": inventory.configured_costs.duplicate(true), "state": state}

func _retry_save() -> void:
	if not persist_blocked: return
	var retry_store := FieldSave.new()
	if not retry_store.configure(OS.get_cmdline_user_args()):
		return
	var verified := Inventory.new()
	if not verified.configure(inventory.configured_costs): return
	var result := retry_store.load_into(verified)
	if result != OK and result != ERR_FILE_NOT_FOUND: return
	if retry_store.write_access_available():
		super()

func _save_outcome(outcome: Dictionary) -> void :
	if outcome.is_empty(): return
	var result: int = outcome.result
	if result != OK:
		if persist_blocked: return
		persist_blocked = true
		inventory.restore(last_good)
		shore_catch.restore(inventory.world_state.get(shore_catch.KEY, {}))
		pending_plot_extent = 0
		showing_plot = false
		_sync_camp_plan(false)
		carry.set_physics_process(false)
		carry.cancel_transfers()
		persist_error = "Field progress paused. Save error %d." % result
		if settlement_loop and settlement_loop.completion.active(): settlement_loop.completion.clear()
		_refresh_field()
	else:
		last_good = outcome.state
		if settlement_loop: settlement_loop.completion.published(int(last_good.settlement.level))

func _service_saves() -> void :
	if not persist_requested: return
	if persist_blocked and not save_scheduler.busy(): return
	save_scheduler.hold(_transfer_in_flight())
	_save_outcome(save_scheduler.poll(_capture_save))

## Warden issue 6: a transfer is any piece flying to a plot, hopper, shelf or
## worksite. Pickups into the hand and the flight timing are unchanged.
func _transfer_in_flight() -> bool:
	for flight: Dictionary in carry.flights:
		if flight.get("to", "") != carry.HAND: return true
	return false

## Finish any running commit and write the newest state now (pause, close, tests).
func flush_saves() -> void :
	if not persist_requested: return
	if persist_blocked and not save_scheduler.busy(): return
	_save_outcome(save_scheduler.flush(_capture_save))

func _finish_player_purchase(id: String) -> void :
	_finish_purchase(id, true)

func _finish_purchase(id: String, player_contact: = false) -> void :
	if persist_blocked: return
	if id in inventory.Transform.OFFERS and not inventory.world_transform.take_presentation(id): return
	var anchor: Node3D = carry.receivers[id]
	if player_contact: present_character_contact(&"build", anchor.global_position)
	_event("purchase", anchor.global_position)
	if id == HEARTH_OFFER:
		reveal_countdown = 0.1
		_event("build", anchor.global_position)
		_event("rise", anchor.global_position)
	else:
		if id not in Progress.STORAGE: exit_required[id] = true
		if id in [Progress.FIRST, Progress.SECOND]:
			field_env.set_perimeter(inventory.world_transform.perimeter_stage(), not access.values.reduced_motion)
			if not orbit_permitted_at(actor.global_position): character_kit.rest()
			if tracks: tracks.refresh_surface()
		elif id == Progress.GARAGE:
			field_env.set_perimeter(inventory.world_transform.perimeter_stage(), false, true)
			snow_truck.restore_scene()
		elif id.begins_with("storage_"):
			depot.pause_purchase(actor.position, anchor)
			if inventory.offer_open(Progress.SECOND):
				var expansion: Node3D = carry.receivers[Progress.SECOND]
				if Reach.payment_distance(expansion, actor.global_position, layout.actor_radius) <= Reach.NEAR:
					# Opening a nearby offer must not turn the same stop into a second purchase.
					exit_required[Progress.SECOND] = true
		elif id == UPGRADE_OFFER or id in Progress.ADDITIONAL_AXES:
			character_kit.set_count(inventory.equipped_axes())
			_upgrade_sparks()
		_event("build", anchor.global_position)
		_event("rise", anchor.global_position)
		_event("victory" if id == UPGRADE_OFFER else "reveal", anchor.global_position)
	_request_plot_extent()
	_refresh_field()

func _upgrade_sparks() -> void :
	for i in 7:
		var angle: = float(i) * TAU / 7.0
		var ray: = Vector3(cos(angle), 0.4 + float(i % 3) * 0.28, sin(angle))
		var glint: = Sprite3D.new()
		glint.texture = UPGRADE_GLINT
		glint.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		glint.pixel_size = 0.005
		glint.shaded = false
		glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		actor.add_child(glint)
		glint.position = Vector3.UP * 0.85 + ray * 0.32
		glint.scale = Vector3.ONE * 0.68
		var tween: = glint.create_tween().set_parallel(true)
		tween.tween_property(glint, "position", Vector3.UP * 0.9 + ray * 1.7, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(glint, "modulate:a", 0.0, 0.21).set_delay(0.09)
		tween.chain().tween_callback(glint.queue_free)

func _apply_hearth(built: bool, animate: bool) -> void :
	camp_active = built
	_sync_play_camera()
	if built and is_instance_valid(boot_warmup): boot_warmup.start_camp_art()
	camp_built.process_mode = Node.PROCESS_MODE_INHERIT if built else Node.PROCESS_MODE_DISABLED
	for body in camp_colliders:
		body.collision_layer = 1 if built else 0
	camp_built.visible = built
	if built and animate:
		actor.global_position = field_env.clear_hearth_footprint(actor.global_position)
	var burned: bool = encounters.has_method("is_structure_down") and encounters.is_structure_down("furnace")
	field_env.set_built(built and not burned, animate)
	field_env.set_perimeter(inventory.world_transform.perimeter_stage() if built else 0, animate and not access.values.reduced_motion)
	if tracks: tracks.refresh_surface()
	if built and not orbit_permitted_at(actor.global_position): character_kit.rest()
	if field_ready: _refresh_field()

func constrain_private_snow_travel() -> void :
	super ()
	if lakeshore and previous_dry_position.is_finite():
		actor.global_position = river.constrain_motion(previous_dry_position, actor.global_position, float(layout.actor_radius))
		actor.global_position = lakeshore.constrain_motion(previous_dry_position, actor.global_position, float(layout.actor_radius))
		if processors:
			actor.global_position = processors.constrain_motion(previous_dry_position, actor.global_position, float(layout.actor_radius))
		if settlement_loop and settlement_loop.conveyors:
			var network = settlement_loop.conveyors.network
			if network:
				actor.global_position = network.constrain_motion(previous_dry_position, actor.global_position, float(layout.actor_radius))
		if counter and counter.active:
			actor.global_position = counter.constrain_actor(previous_dry_position, actor.global_position, float(layout.actor_radius))
		_keep_gate_travelers_apart()

func _keep_gate_travelers_apart() -> void :
	if not camp_active or not survivor or not survivor.can_defend(): return
	var worker: Vector3 = survivor.actor.global_position
	var separation: = 0.71
	var after: = (actor.global_position - worker).slide(Vector3.UP)
	if after.length_squared() >= separation * separation: return
	var before: = (previous_dry_position - worker).slide(Vector3.UP)
	if after.length_squared() >= before.length_squared(): return
	for gate in gates:
		if not gate.active: continue
		var at: Vector3 = gate.to_local(worker)
		if absf(at.x) > gate.HALF_SPAN or absf(at.z) > gate.APPROACH_DEPTH: continue
		actor.global_position = previous_dry_position
		actor.velocity = actor.velocity.slide(before.normalized())
		return

func orbit_permitted_at(world_position: Vector3) -> bool:
	if snow_truck.mounted or field_env.is_inside_camp(world_position) or fuel_salvage.blocks_orbit(world_position): return false
	if not player_wardrobe.roster_motion: return true
	return not player_wardrobe.t06_preview and player_character() == 6 and not runner_requested_motion\
	and roster_action.action.is_empty() and context.descriptor.get("kind") == "gather" and not context.selected().is_empty()

func _step_receivers(action_id: Variant = null) -> void :
	if action_id == null:
		context.tick(self, 1.0 / Engine.physics_ticks_per_second)
		action_id = context.selected()
	var id: = String(action_id)
	var selected: = id.trim_prefix("pad:") if id.begins_with("pad:") else ""
	var depot_target: String = context.depot_target
	if selected != carry.visit_target and not carry.visit_target.begins_with("work:"):
		carry.stop_visit(carry.visit_target)


	if action_id == "" and depot_target == carry.STOCK and depot.visit != "done":


		depot.visit = "load"
	else:
		depot.step(actor.global_position, selected if selected == depot_target else "")
	if not selected.is_empty() and selected != depot_target:
		carry.visit(selected)

func _can_fund_vehicle_offer(id: String) -> bool:
	if not snow_truck.initialized: return false
	if id == Progress.GARAGE and not snow_truck.can_build(): return false
	var bill: = inventory.remaining(id)
	for kind: String in bill:
		if int(bill[kind]) <= 0: continue
		if int(inventory.carried.get(kind, 0)) > 0: return true
		if inventory.storage_open(kind) and int(inventory.stored.get(kind, 0)) > 0: return true
	return false

# 0.10.8 (item 3): a player pushing the stick without moving for
# STUCK_CHECK_SECONDS inside camp is checked for a walkable route out and
# moved to the nearest public floor if there is none. Conveyor rebuilds
# already run the same check through clear_installed_floor().
const STUCK_CHECK_SECONDS: = 0.6
var stuck_seconds: = 0.0
var egress_feet: = Vector3.INF

func _check_egress(dt: float) -> void :
	if not camp_active or snow_truck.mounted or not settlement_loop or not settlement_loop.conveyors or not settlement_loop.conveyors.network:
		stuck_seconds = 0.0
		return
	var aisles = settlement_loop.conveyors.network.aisles
	if not aisles: return
	var feet: = actor.global_position
	var moved: = feet.distance_to(egress_feet) if egress_feet.is_finite() else 1.0
	egress_feet = feet
	stuck_seconds = stuck_seconds + dt if runner_requested_motion and moved < 0.002 else 0.0
	if stuck_seconds < STUCK_CHECK_SECONDS: return
	stuck_seconds = 0.0
	if not aisles.route_out_ok(feet, float(layout.actor_radius)):
		clear_installed_floor(aisles)
		egress_feet = actor.global_position

func clear_installed_floor(aisles) -> void :
	var feet: = actor.global_position
	var clear: Vector3 = aisles.resume_position(feet, float(layout.actor_radius))
	if not clear.is_equal_approx(feet):
		actor.global_position = clear
		previous_dry_position = clear
		tracks.reset_actor(actor)
	if survivor and survivor.actor and survivor.actor.is_visible_in_tree():
		var companion: Node3D = survivor.actor
		var stand: Vector3 = aisles.resume_position(companion.global_position, float(layout.actor_radius))
		if not companion.global_position.is_equal_approx(stand):
			companion.global_position = stand
			tracks.reset_actor(companion)

func _clear_paid_machine_site() -> void :
	if not processors or not lakeshore: return
	var radius: = float(layout.actor_radius) + 0.035
	var at: = actor.global_position
	var point: = Vector2(at.x, at.z)
	for kind: String in Progress.MACHINES:
		if not inventory.is_machine_owned(kind): continue
		var rect: Rect2 = lakeshore._footprint(radius) if kind == "meat" else processors._rect(kind, radius)
		if not rect.has_point(point): continue


		var exits: = [Vector2(rect.position.x - 0.01, point.y), Vector2(rect.end.x + 0.01, point.y), Vector2(point.x, rect.end.y + 0.01)]
		var closest: Vector2 = exits[2]
		for edge: Vector2 in exits:
			if point.distance_squared_to(edge) < point.distance_squared_to(closest): closest = edge
		actor.global_position = Vector3(closest.x, at.y, closest.y)
		previous_dry_position = actor.global_position
		return

func _sync_play_camera() -> void:
	var span: float = CampCatalog.play_span(field_env.camp_plan()) if camp_active else trial_camera.NORMAL_SPAN
	trial_camera.set_play_span(camera, span)

func _sync_camp_plan(animate: bool) -> void:
	if not camp_layout: return
	var extent := CampCatalog.extent_level(inventory)
	if extent == field_env.camp_layout_level: return
	var stage: int = inventory.world_transform.perimeter_stage() if camp_active else 0
	field_env.set_perimeter(stage, animate and not access.values.reduced_motion)
	camp_layout.apply_defaults()
	_sync_core_pads()
	if not showing_plot:
		_sync_shore_dressing()
	_sync_play_camera()
	if tracks: tracks.refresh_surface()
	camp_layout.layout_changed.emit()

func _request_plot_extent() -> void:
	# A payment can refresh the field before its purchase callback returns.
	# The active reveal owns the extent until its floor and finished art publish.
	if showing_plot: return
	var extent := CampCatalog.extent_level(inventory)
	if extent == field_env.camp_layout_level:
		pending_plot_extent = 0
		return
	pending_plot_extent = extent
	if _plot_presentation_safe() and not settlement_loop.ready():
		_commit_plot_extent()

func _plot_presentation_safe() -> bool:
	return not persist_blocked and reset_time <= 0.0 and player_hp > MAX_HP * 0.25 and encounters.raids.clock.phase == "quiet"

func _commit_plot_extent(animate := true, reveal_time := 0.85) -> void:
	if pending_plot_extent == 0 or showing_plot: return
	pending_plot_extent = 0
	_event("gate_latch", Vector3(0, 0, field_env.south_gate_z()))
	if not animate or access.values.reduced_motion or not is_physics_processing():
		_sync_camp_plan(false)
		return
	showing_plot = true
	var unlocked: String = CampCatalog.PLOT_RECEIPTS.get(CampCatalog.extent_level(inventory), "")
	var project: Dictionary = CampCatalog.plan(int(inventory.settlement.level)).projects.get(unlocked, {})
	var lock_label: Label3D = field_env.locked_plots.get_node_or_null(NodePath(String(project.get("plot", "_"))))
	if lock_label != null:
		var dropped := lock_label.duplicate() as Label3D
		field_env.add_child(dropped)
		dropped.global_position = lock_label.global_position
		dropped.text = "🔒"
		var chains := create_tween().set_parallel()
		chains.tween_property(dropped, "position:y", dropped.position.y - 0.38, 0.20)
		chains.tween_property(dropped, "modulate:a", 0.0, 0.20)
		await chains.finished
		dropped.queue_free()
		if persist_blocked or not showing_plot: return
		reveal_time -= 0.20
	# The floor is committed before the paid art is presented. This timer
	# affects only presentation, so coming back to an earned receipt is safe.
	var old_floor: Mesh = field_env.packed_floor.mesh
	_sync_camp_plan(true)
	var new_floor: Mesh = field_env.packed_floor.mesh
	if old_floor == new_floor:
		showing_plot = false
		return
	var opened_extent := field_env.camp_layout_level
	field_env.packed_floor.mesh = old_floor
	var wall_time := minf(0.25, reveal_time * 0.5)
	await get_tree().create_timer(wall_time, false).timeout
	if field_env.camp_layout_level == opened_extent:
		field_env.packed_floor.mesh = new_floor
	if persist_blocked: return
	await get_tree().create_timer(reveal_time - wall_time, false).timeout
	if persist_blocked: return
	showing_plot = false
	_rebuild_campaign_pads()
	_sync_shore_dressing()
	_refresh_field()

func _sync_shore_dressing() -> void:
	var level: int = field_env.camp_layout_level
	if level == shore_dressing_level: return
	shore_dressing_level = level
	if shore_dressing.get_parent() == null: add_child(shore_dressing)
	for child in shore_dressing.get_children():
		shore_dressing.remove_child(child)
		child.queue_free()
	if level < 8: return
	var kit := preload("res://field_station_kit.gd")
	var models := {"shore.ice_barrel": "cargo_crate", "shore.ice_saw": "fishing_winch"}
	if level >= 11:
		models = {"shore.rack": "fishing_rack", "shore.winch": "fishing_winch",
			"shore.catch_crate": "fish_crate_empty", "shore.cooker_inlet": "fish_crate_empty"}
		var dock := CampCatalog.slot(field_env.camp_plan(), "shore.dock")
		shore_dressing.add_child(kit.dock_deck(CampCatalog.point(dock.xz), CampCatalog.point(dock.size)))
		var geometry := preload("res://field_conveyor_geometry.gd").new()
		shore_dressing.add_child(geometry)
		if shore_catch.path.is_empty(): shore_catch.build(field_env.camp_plan())
		var path := shore_catch.path
		if path.size() >= 2:
			var gauge := preload("res://field_conveyor_gauge.gd").new()
			gauge.setup(self, {"catch": path}, Vector3.INF)
			geometry.gauge = gauge
			geometry.fitted.gauge = gauge
			geometry.setup()
			geometry.survey({"catch": path})
			geometry.track(path)
			geometry.finish()
	for key: String in models:
		var slot := CampCatalog.slot(field_env.camp_plan(), key)
		var at := CampCatalog.point(slot.xz)
		var fixture := kit.instantiate(models[key])
		shore_dressing.add_child(fixture)
		fixture.position = Vector3(at.x, 0.0, at.y)
		if key == "shore.catch_crate":
			shore_catch.empty_crate = fixture
			fixture.visible = shore_catch.ready_count == 0
		elif key == "shore.cooker_inlet":
			shore_catch.empty_inlet = fixture
			fixture.visible = shore_catch.raw_inlet == 0

func _sync_core_pads(layout_level := 0) -> void:
	if not camp_layout: return
	if settlement_loop and settlement_loop.works:
		settlement_loop.works.place_rescue_pad()
	var pad_level := layout_level if layout_level > 0 else campaign_layout_level
	for id: String in [Progress.FIRST, Progress.SECOND, Progress.AXES] + Progress.ADDITIONAL_AXES:
		var mark: Node3D = offer_floors.get(id)
		if not is_instance_valid(mark): continue
		# Legacy payment positions can land on the exterior side of an
		# irregular wall. Keep the plate and its approach on the same side.
		var preferred: Vector2 = Progress.POSITIONS[id]
		if inventory.campaign and id not in [Progress.FIRST, Progress.SECOND]:
			# Shelf-funded upgrades need a clear path from the storehouse.
			preferred = CampCatalog.point(CampCatalog.data.orbit_upgrade_xz)
		# The axe deck is 2.613 m wide. Turn its narrow edge toward the west wall.
		var yaw := 0.0 if id in [Progress.FIRST, Progress.SECOND] else PI * .5
		mark.set_deck_yaw(yaw)
		var at := _campaign_payment_position(mark, preferred)
		mark.global_position = Vector3(at.x, mark.global_position.y, at.y)
		mark.set_meta(&"outside_camp_payment", not camp_layout.inside(at))
		Reach.forget(mark)
	for id in ["camp_cooker", "saw_bench", "quarry_drill", "watchtower"]:
		var mark: Node3D = offer_floors.get(id)
		if not is_instance_valid(mark): continue
		var slot := CampCatalog.slot(CampCatalog.plan(pad_level), id)
		if slot.is_empty():
			if not inventory.campaign:
				# A legacy-only plot can keep its original coordinates, but
				# payment must approach from its real side of the new fence.
				var old := Vector2(mark.global_position.x,mark.global_position.z)
				mark.set_meta(&"outside_camp_payment", not camp_layout.inside(old))
			continue
		var size := CampCatalog.point(slot.size)
		var approach := Vector2(-size.x * 0.5 - 0.87, 0.0) if id == "watchtower" else Vector2(0.0, size.y * 0.5 + 0.87)
		if id == "saw_bench" and pad_level < 7:
			# Use the walk gap by the storehouse, clear of the south palisade.
			approach = Vector2(-size.x * 0.5 - 0.75, 0.30)
		elif id == "quarry_drill" and field_env.camp_layout_level == 2:
			# Expose the east payment edge between the new drill and the wall.
			approach.x = .75
		var at := CampCatalog.point(slot.xz) + approach
		if id == "watchtower" and inventory.campaign and field_env.camp_layout_level == 1:
			var clear_at: Vector2 = camp_layout.payment_pad_position(mark, at, camp_layout.obstacles())
			at = clear_at if clear_at.is_finite() else _campaign_payment_position(mark, at)
		else:
			at = _campaign_payment_position(mark, at)
		mark.global_position = Vector3(at.x, mark.global_position.y, at.y)
		mark.set_deck_yaw(0.0)
		mark.set_meta(&"outside_camp_payment", not camp_layout.inside(at))
		Reach.forget(mark)

func _campaign_payment_position(mark: Node3D, at: Vector2) -> Vector2:
	if inventory.campaign and field_env.camp_layout_level <= Progress.Levels.WORLD_01.size():
		var inside: Vector2 = camp_layout.payment_pad_position(mark, at)
		if inside.is_finite(): return inside
	if camp_layout.inside(at): return at
	var edge := CampCatalog.nearest_edge(field_env.camp_fence, at)
	# Keep the player and a carried parcel clear of the wall during a payment.
	return edge + edge.direction_to(at) * 1.25 if edge.distance_to(at) < 1.25 else at

func _sync_smokehouse() -> void:
	var stage := 0
	if inventory.work_owned("smokehouse"): stage = 3
	elif inventory.work_owned("smokehouse_step2"): stage = 2
	elif inventory.work_owned("smokehouse_step1"): stage = 1
	if smokehouse and stage < smokehouse.stage:
		smokehouse.collision_layer = 0
		smokehouse.hide()
		smokehouse.queue_free()
		smokehouse = null
		camp_layout.set_smokehouse(Rect2())
	if stage == 0: return
	if not smokehouse:
		smokehouse = load("res://levels/smokehouse.gd").new()
		smokehouse.install(self)
		camp_layout.set_smokehouse(smokehouse.footprint)
		# A work order can be bought remotely while standing on its site.
		var apron: Rect2 = smokehouse.footprint.grow(layout.actor_radius+0.05)
		if apron.has_point(Vector2(actor.position.x,actor.position.z)):
			actor.position.z = apron.end.y
			previous_dry_position = actor.global_position
	var smoking: bool = inventory.world_state.world_01_works.trade == "jerky" and inventory.settlement.counter_stock > 0
	smokehouse.sync(self,stage,smoking)

func _refresh_field() -> void :
	field_refresh_pending = false
	if field_ready and not showing_plot and CampCatalog.extent_level(inventory) != field_env.camp_layout_level:
		_request_plot_extent()
	if field_ready and not campaign_pending.is_empty() and campaign_layout_level != int(inventory.settlement.level):
		_rebuild_campaign_pads()
	if pending_plot_extent > 0 or showing_plot: return
	if inventory.settlement.level >= 11 or smokehouse: _sync_smokehouse()
	if inventory.settlement.level >= 13 or field_env.yard_run: field_env.sync_yard_run()
	if inventory.settlement.level >= 14 or counter.lane_floor: counter.sync_lane()
	if inventory.settlement.level >= 15 or (defense_tower.art and defense_tower.art.fitting_stage > 0):
		defense_tower.sync_fittings()
		if east_tower: east_tower.sync_fittings()
	if processors: processors.refresh_ownership()
	if lakeshore: lakeshore.refresh_ownership()
	depot.refresh(camp_active)
	field_env.set_payment(inventory.remaining(HEARTH_OFFER))
	field_env.upgrade_anchor.hide()
	var left: int = inventory.remaining(HEARTH_OFFER).wood
	field_env.set_payment_progress(1.0 - float(left) / inventory.costs[HEARTH_OFFER].wood)
	for id in offer_floors:
		var chosen: bool = id not in Progress.LINES or (settlement_loop and settlement_loop.conveyors and settlement_loop.conveyors.menu.selected == id)
		if id in Progress.ADDITIONAL_AXES:
			chosen = opening_hud.camp_dock.tracking == id or inventory.paid[id].values().any( func(value): return value > 0)
		offer_floors[id].set_due(inventory, id, camp_active and chosen and inventory.offer_open(id))
		if id in campaign_pending and inventory.complete(id): _present_paid_project(id)
	_publish_l2_tender()
	next_project = Progress.next_build(inventory)
	last_notice = ""
	_sync_reach_footprints()
	hud_refresh_pending = false
	_refresh_hud_field(current_music == "threat")

## Warden issue 3 (0.10.8): a built machine's plot accepts payment/deposits
## from every side of the building, not only from the plot in front of it.
const REACH_FOOTPRINT_IDS: = ["camp_cooker", "saw_bench", "quarry_drill"]
func _sync_reach_footprints() -> void :
	if not camp_layout or not camp_layout.world: return
	for id: String in REACH_FOOTPRINT_IDS:
		if not offer_floors.has(id): continue
		var plot: Node3D = offer_floors[id]
		var built: bool = inventory.complete(id)
		var rect: Rect2 = camp_layout.footprint(id, camp_layout.center(id)) if built else Rect2()
		if built and rect.has_area():
			if plot.get_meta(&"building_footprint", Rect2()) != rect:
				plot.set_meta(&"building_footprint", rect)
				Reach.forget(plot)
		elif plot.has_meta(&"building_footprint"):
			plot.remove_meta(&"building_footprint")
			Reach.forget(plot)

func _refresh_hud_field(danger: bool) -> void :
	opening_hud.set_health(player_hp, MAX_HP)
	var hint: = ""
	var activity := ""
	var offer := ""
	opening_hud.set_save_error(persist_error if persist_blocked else "")
	if playground_reset_time > 0.0: hint = Progress.PLAYGROUND_RESET_NOTICE
	elif reset_time > 0: hint = "Returning to camp…" if camp_active else "Returning to the hearth plot…"
	else:
		if not next_project.is_empty():
			offer = next_project
			hint = build_hint(next_project)
		else:
			hint = "All camp purchases complete."
		for id in inventory.costs:
			if id in Progress.STORAGE or not inventory.offer_open(id): continue
			var anchor: Node3D = carry.receivers.get(id)
			if is_instance_valid(anchor) and anchor.is_visible_in_tree() and Reach.plot_distance(anchor, actor.position) <= Reach.NEAR:
				offer = id
				hint = build_hint(id)
		if depot.apron.visible and (depot.at_apron(actor.position) or depot.at_loading_area(actor.position) or (depot.upgrade_mark.visible and depot.on_upgrade_side(actor.position))): hint = depot.hint()
	if settlement_loop and not persist_blocked and reset_time <= 0:
		hint = settlement_loop.hint(hint, false)
		activity = context.feedback(self)
		if not danger and settlement_loop.exchange and depot.at_loading_area(actor.global_position):
			var receipt: String = settlement_loop.exchange.storage_receipt()
			if not receipt.is_empty(): activity = receipt
			var raw_receipt: String = depot.delivery_feedback()
			if not raw_receipt.is_empty(): activity = raw_receipt
		var oil_hint: String = depot.refinery_hint(actor.global_position)
		if not danger and activity.is_empty() and not oil_hint.is_empty(): activity = oil_hint
		var special: String = roster_action.feedback()
		if not special.is_empty(): activity = special
		if not camp_active and inventory.world_transform.perimeter_stage() == 1:
			hint = "Raising the hearth…"
		if is_instance_valid(tutorial) and tutorial.is_inside_tree():
			tutorial.planned_hint = hint
			tutorial.refresh()
			hint = tutorial.objective_message(hint)
			if not tutorial.active_step.is_empty(): offer = tutorial.active_step
	if persist_blocked and not opening_hud.objective_message.is_empty():
		hint = opening_hud.objective_message
	var attacking: = danger and enemies.any( func(wolf):
		return is_instance_valid(wolf) and wolf.hp > 0 and wolf.aim_role == "player" and wolf.state in ["windup", "lunge"])
	opening_hud.set_threat(danger and not persist_blocked and reset_time <= 0, attacking)
	if not inventory.costs.has(offer) or not hint.begins_with(Progress.offer_title(offer)): offer = ""
	var carried: Dictionary = carry.carried_raw()
	var notice := str([carried.values(), hint, activity, offer])
	if notice == last_notice: return
	last_notice = notice
	opening_hud.field_status(carried, hint, activity if activity != hint else "", offer)

func build_hint(id: String, anchor: Node3D = null) -> String:
	var title := Progress.offer_title(id)
	if id in [Progress.GARAGE, Progress.TRUCK] and not snow_truck.initialized:
		return "Snow vehicle assets are being prepared."
	if id == Progress.GARAGE and not snow_truck.can_build(): return "Clear the garage site in Camp Layout."
	var price := Progress.price_text(inventory.remaining(id))
	if price.is_empty(): return title
	var target: Node3D = anchor if is_instance_valid(anchor) else carry.receivers.get(id)
	if not is_instance_valid(target): return "%s · %s" % [title, price]
	var range_m: = actor.global_position.distance_to(target.global_position)
	if range_m < 1.5: return "%s · %s" % [title, price]
	var screen: = camera.unproject_position(target.global_position) - camera.unproject_position(actor.global_position)
	var directions: = ["→", "↘", "↓", "↙", "←", "↖", "↑", "↗"]
	var direction: String = directions[posmod(roundi(screen.angle() / (PI / 4.0)), 8)]
	return "%s · %s  %s %d m" % [title, price, direction, roundi(range_m)]


func rescue_survivor() -> bool:
	if context.dispatching and context.selected() != "survivor": return false
	if not settlement_loop.rescue(): return false
	present_character_contact(&"rescue", survivor.actor.global_position)
	return true

func claim_worker_wood(token: String) -> bool:
	return settlement_loop.claim_worker_wood(token)

func receive_worker_wood() -> bool:
	return settlement_loop.deliver_worker_wood()

func cook_meal() -> bool:
	return settlement_loop.cook()

func serve_meal(order: int) -> bool:
	return settlement_loop.serve(order)

func enter_next_level() -> bool:
	return settlement_loop.enter_next_level()

func owl_contact(wolf, at: Vector3) -> bool:
	if not settlement_loop.can_transact() or not owl.eligible_owner() or not enemies.has(wolf): return false
	if not is_instance_valid(wolf) or not wolf.can_receive_swirl() or field_env.is_inside_camp(wolf.global_position) or not at.is_finite(): return false
	if not owl.permits_contact(wolf, at): return false

	# Legacy hit counts require historical meat ownership in v18.
	var legacy: bool = owl.Crew.ever_owned_owl(inventory.settlement)
	if legacy: inventory.settlement.owl_hits += 1
	if not wolf.receive_hit(Pets.catalog.power.damage, at, true):
		if legacy: inventory.settlement.owl_hits -= 1
		return false
	if not settlement_loop.commit_receipt("owl_hit",at): return false
	pet_assist.emit("pet_owl","fight")
	return true

# Positions come from the authored reservations. Pending outlying pads stay
# at the perimeter until their paid extent exists.
func _rebuild_campaign_pads() -> void:
	if showing_plot: return
	var stage := campaign_stage(int(inventory.settlement.level))
	for id: String in stage.ids: _stage_campaign_pad(stage, id)
	publish_campaign_stage(stage)
	if settlement_loop and settlement_loop.completion:
		settlement_loop.completion.layout_changed()

func campaign_stage(ordinal: int) -> Dictionary:
	var stage := {"ordinal": ordinal, "root": Node3D.new(), "ids": [], "marks": {}, "pieces": {}, "waiting": {}, "assets": {},
		"reserved": []}
	stage.root.name = "PreparedCampaign"
	stage.root.hide()
	field_env.add_child(stage.root)
	if ordinal < 2 or camp_layout == null: return stage
	stage.reserved = camp_layout.campaign_pad_reservations()
	var projects: Dictionary = CampCatalog.plan(ordinal).projects
	for id: String in campaign_pending:
		if projects.has(Progress.Levels.offer_definition(id).id) and inventory.costs.has(id) and Progress.Levels.offer_available(id, ordinal):
			stage.ids.append(id)
	return stage

func _l2_wing_presented(pieces: Dictionary, marks: Dictionary) -> bool:
	if field_env.camp_layout_level < 2 or showing_plot or pending_plot_extent > 0: return false
	var east_wing: String = CampCatalog.PLOT_RECEIPTS[2]
	var completed: Node3D = pieces.get(east_wing)
	return is_instance_valid(completed) and completed != marks.get(east_wing)

func _l2_tender_presented() -> bool:
	return offer_floors.has(Inventory.L2_SECOND_TENDER)

func _publish_l2_tender() -> void:
	var id := Inventory.L2_SECOND_TENDER
	if campaign_layout_level != 2 or _l2_tender_presented() or not _l2_wing_presented(campaign_pieces, offer_floors): return
	var stage := campaign_stage(2)
	# Reserve the actual open pad decks as well as the service and structure
	# footprints when installing this additional tender into a live camp.
	for other: String in offer_floors:
		if other not in campaign_pending or not inventory.offer_open(other): continue
		var mark: Node3D = offer_floors[other]
		var occupied: Rect2 = camp_layout.payment_pad_bounds(mark)
		occupied.position += camp_layout.xz(mark.global_position)
		stage.reserved.append(occupied)
	_stage_campaign_pad(stage, id, true)
	if stage.marks.has(id):
		_publish_campaign_pad(stage, id)
		campaign_art_waiting.merge(stage.waiting, true)
	stage.root.queue_free()

func _stage_campaign_pad(stage: Dictionary, id: String, live := false) -> bool:
	if id == Inventory.L2_SECOND_TENDER and not live and not _l2_wing_presented(stage.pieces, stage.marks):
		return true
	var mark := OfferFloor.new()
	stage.root.add_child(mark)
	var row := Progress.Levels.offer_definition(id)
	mark.install_custom(field_env, id, Vector3.ZERO, row.title, row.bill.keys())
	var offer: Dictionary = CampCatalog.plan(stage.ordinal).projects[row.id]
	var at := CampCatalog.point(offer.xz)
	if not inventory.complete(id):
		if field_env.camp_layout_level < stage.ordinal:
			at = CampCatalog.point(offer.get("tender_before_expansion_xz", offer.xz))
		if stage.ordinal <= Progress.Levels.WORLD_01.size():
			var with_clearance := Vector2.INF
			if id == Inventory.L2_SECOND_TENDER:
				var tender: Vector3 = camp_layout.fit_l2_tender(mark, at, stage.reserved)
				if tender.is_finite():
					with_clearance = Vector2(tender.x, tender.z)
					mark.set_deck_yaw(tender.y)
			else:
				with_clearance = camp_layout.payment_pad_position(mark, at, stage.reserved)
			if with_clearance.is_finite():
				at = with_clearance
			else:
				at = _campaign_payment_position(mark, at)
			var occupied: Rect2 = camp_layout.payment_pad_bounds(mark)
			occupied.position += at
			stage.reserved.append(occupied)
		else:
			at = _campaign_payment_position(mark, at)
	mark.position = Vector3(at.x, 0.0, at.y)
	mark.set_meta(&"outside_camp_payment", not camp_layout.inside(at))
	if inventory.complete(id) and not showing_plot and pending_plot_extent == 0:
		stage.pieces[id] = _make_campaign_piece(id, mark, stage.waiting, stage.assets)
	stage.marks[id] = mark
	return true

func publish_campaign_stage(stage: Dictionary) -> void:
	campaign_layout_level = stage.ordinal
	campaign_art_waiting = stage.waiting
	for id: String in campaign_pending:
		if not offer_floors.has(id): continue
		carry.receivers.erase(id)
		var old: Node3D = offer_floors[id]
		offer_floors.erase(id)
		campaign_pieces.erase(id)
		old.hide()
		old.queue_free()
	_sync_core_pads()
	for id: String in stage.marks:
		_publish_campaign_pad(stage, id)
	stage.root.queue_free()

func _publish_campaign_pad(stage: Dictionary, id: String) -> void:
	var mark: Node3D = stage.marks[id]
	mark.reparent(field_env, false)
	offer_floors[id] = mark
	carry.define_receiver(id, mark)
	mark.set_due(inventory, id, inventory.offer_open(id))
	if stage.pieces.has(id):
		campaign_pieces[id] = stage.pieces[id]
		mark.show()

func _present_paid_project(id: String, prepared := {}) -> void:
	var mark: Node3D = offer_floors[id]
	mark.show()
	if campaign_pieces.has(id): return
	var projects: Dictionary = CampCatalog.plan(campaign_layout_level).projects
	var authored: Dictionary = projects.get(Progress.Levels.offer_definition(id).id, {})
	if not authored.is_empty():
		var at := CampCatalog.point(authored.xz)
		mark.global_position = Vector3(at.x, mark.global_position.y, at.y)
		mark.set_deck_yaw(0.0)
		mark.set_meta(&"outside_camp_payment", not camp_layout.inside(at))
		Reach.forget(mark)
	campaign_pieces[id] = _make_campaign_piece(id, mark, campaign_art_waiting, prepared)

func _make_campaign_piece(id: String, mark: Node3D, waiting: Dictionary, prepared: Dictionary) -> Node3D:
	var row := Progress.Levels.offer_definition(id)
	var assets: Array = row.get("station_kit", [])
	if row.get("visible_piece", {}).get("id") == "log_stack_storehouse":
		# The permanent storehouse represents this receipt.
		mark.hide()
		return depot.house
	if assets.is_empty():
		mark.price.hide()
		mark.set_fill(1.0)
		var piece_id := str(row.get("visible_piece", {}).get("id", ""))
		if piece_id == "log_stack_storehouse":
			# The east-wing works used to leave a stacked log pile beside the
			# quarry drill. Wood lives in the storehouse, so the completed
			# marker stays empty and the later tender can still tell it apart
			# from the payment pad.
			var bare := Node3D.new()
			bare.name = piece_id
			mark.add_child(bare)
			return bare
		return mark
	if assets.any(func(asset): return asset != "pad_stock" and not ResourceLoader.exists(String(campaign_art[asset]))):
		# Keep the real payment marker and receipt available while Play supplies
		# the optional finished asset. The final mesh fits inside this pad.
		mark.price.hide()
		mark.set_fill(1.0)
		waiting[id] = true
		return mark
	var piece := Node3D.new()
	piece.name = row.visible_piece.id
	mark.add_child(piece)
	var top := 0.0
	if "pad_stock" in assets:
		var platform := preload("res://field_station_pad.gd").create("stock")
		piece.add_child(platform)
		var platform_bounds: AABB = platform.transform * platform.get_aabb()
		top = platform_bounds.end.y
	for asset: String in assets:
		if asset == "pad_stock": continue
		var packed: PackedScene = prepared.get(asset)
		if packed == null:
			packed = load(String(campaign_art[asset])) as PackedScene
		var model := packed.instantiate() as Node3D
		var boxes: Array[AABB] = []
		FieldArt._bounds(model, Transform3D.IDENTITY, boxes)
		if boxes.is_empty():
			model.free()
			continue
		var bounds: AABB = boxes[0]
		for box: AABB in boxes: bounds = bounds.merge(box)
		var footprint: Rect2 = camp_layout._plot_rect(mark, Vector2.ZERO)
		var fit := minf(1.0, minf(footprint.size.x / maxf(bounds.size.x,0.001), footprint.size.y / maxf(bounds.size.z,0.001)))
		model.scale *= fit
		model.position += Vector3(-bounds.get_center().x*fit, top-bounds.position.y*fit, -bounds.get_center().z*fit)
		top += bounds.size.y * fit
		piece.add_child(model)
	for child: Node3D in mark.get_children():
		if child != piece: child.hide()
	return piece
