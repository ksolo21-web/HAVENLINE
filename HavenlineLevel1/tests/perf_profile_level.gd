extends SceneTree
## Fixed-step workload on the shipping field. Renderer counters are sampled after draw.
const Registry = preload("res://levels/level_registry.gd")
const Field = preload("res://field_opening.tscn")
const Profile = preload("res://opening_save.gd")
const Quality = preload("res://orbit_visual_quality.gd")
const STEP := 1.0 / 60.0
const FRAMES := 60
const OPENING_PAYMENT_FRAME := 24
const MONITORS := {
	"draw_calls": Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME,
	"primitives": Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME,
	"objects": Performance.RENDER_TOTAL_OBJECTS_IN_FRAME,
	"nodes": Performance.OBJECT_NODE_COUNT,
	"orphan_nodes": Performance.OBJECT_ORPHAN_NODE_COUNT,
	"process_ms": Performance.TIME_PROCESS,
	"physics_process_ms": Performance.TIME_PHYSICS_PROCESS,
	"physics_active_objects": Performance.PHYSICS_3D_ACTIVE_OBJECTS,
	"collision_pairs": Performance.PHYSICS_3D_COLLISION_PAIRS,
	"texture_bytes": Performance.RENDER_TEXTURE_MEM_USED,
	"buffer_bytes": Performance.RENDER_BUFFER_MEM_USED,
	"video_bytes": Performance.RENDER_VIDEO_MEM_USED,
	"static_peak_bytes": Performance.MEMORY_STATIC_MAX,
}

# Read-only observation of the ordinary engine (no debugger). Physics is
# bracketed by the scene's physics signal and the following physics/process
# signal. Process includes drawing through frame_post_draw. Engine TIME_*
# monitors below remain the source of the normal gate's full-engine peaks.
class FrameTrace extends RefCounted:
	var rows: Array[Dictionary] = []
	var field
	var areas: Array[Area3D] = []
	var physics_start := 0
	# Linux exposes task CPU time and runnable-queue delay through schedstat.
	# Reading the main thread here separates waiting for CPU from executing.
	var sched: FileAccess
	var step_sched := PackedInt64Array()
	var cpu_us := 0
	var wait_us := 0
	var process_start := 0
	var step_us: Array[int] = []
	var physics_nodes := 0
	var physics_meshes := 0
	var area_events := 0
	var warmed := 0
	var initial_objects := 0
	var previous_chunk := Vector2i.ZERO
	var waits: Array = []

	func observe_area(area: Area3D) -> void:
		areas.append(area)
		area.area_entered.connect(on_overlap)
		area.body_entered.connect(on_overlap)

	func on_overlap(_other: Node3D) -> void:
		area_events += 1

	func on_node(node: Node) -> void:
		if node is Area3D: observe_area(node)
		if Engine.is_in_physics_frame():
			physics_nodes += 1
			if node is MeshInstance3D: physics_meshes += 1

	func scheduler_sample() -> PackedInt64Array:
		if not sched: return PackedInt64Array()
		sched.seek(0)
		var values := sched.get_buffer(128).get_string_from_ascii().strip_edges().split(" ", false)
		if values.size() < 2: return PackedInt64Array()
		return PackedInt64Array([values[0].to_int(), values[1].to_int()])

	func end_step(now: int) -> void:
		if not physics_start: return
		step_us.append(now - physics_start)
		var end := scheduler_sample()
		if end.size() == 2 and step_sched.size() == 2:
			cpu_us += (end[0] - step_sched[0]) / 1000
			wait_us += (end[1] - step_sched[1]) / 1000

	func physics_begin() -> void:
		var now := Time.get_ticks_usec()
		end_step(now)
		step_sched = scheduler_sample()
		physics_start = now

	func process_begin() -> void:
		process_start = Time.get_ticks_usec()
		end_step(process_start)
		physics_start = 0

	func record(index: int, action: String) -> void:
		var now := Time.get_ticks_usec()
		var overlaps := 0
		for area in areas:
			if is_instance_valid(area) and area.monitoring and area.is_inside_tree():
				overlaps += area.get_overlapping_bodies().size() + area.get_overlapping_areas().size()
		var warmer = field.get_node_or_null("BootWarmup")
		var loaded: int = warmer.warmed.size() if warmer else 0
		var objects := int(Performance.get_monitor(Performance.OBJECT_COUNT))
		var chunk: Vector2i = field.world_landscape.center_chunk
		rows.append({"frame":index, "route_action":action, "sync_waits":waits.duplicate(),
			"physics_ms":float(step_us.max())/1000. if not step_us.is_empty() else 0.,
			"physics_thread_cpu_ms":cpu_us/1000. if step_sched.size()==2 else null,
			"physics_thread_runqueue_ms":wait_us/1000. if step_sched.size()==2 else null,
			"physics_steps":step_us.size(), "physics_step_us":step_us,
			"process_ms":(now-process_start)/1000.,
			"engine_physics_monitor_ms":Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.,
			"engine_process_monitor_ms":Performance.get_monitor(Performance.TIME_PROCESS)*1000.,
			"draw_calls":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			"primitives":Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
			"camera_x":field.camera.global_position.x, "camera_z":field.camera.global_position.z, "camera_span":field.camera.size,
			"active_bodies":Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS),
			"collision_pairs":Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS),
			"area_overlaps":overlaps, "area_enter_events":area_events,
			"navigation_agents":Performance.get_monitor(Performance.NAVIGATION_AGENT_COUNT),
			"navigation_map_iteration":NavigationServer3D.map_get_iteration_id(field.get_world_3d().navigation_map),
			"active_enemies":field.enemies.size(), "live_rocks":field.rocks.size(), "live_trees":field.trees.size(),
			"player_x":field.actor.global_position.x, "player_z":field.actor.global_position.z,
			"chunk_center_changed":chunk != previous_chunk, "chunk_x":chunk.x, "chunk_z":chunk.y,
			"warm_entries_added":loaded-warmed, "pending_art_loads":warmer.pending.size() if warmer else 0,
			"nodes_added_in_physics":physics_nodes, "meshes_added_in_physics":physics_meshes,
			"object_count_delta":objects-initial_objects, "static_bytes":Performance.get_monitor(Performance.MEMORY_STATIC)})
		waits.clear()
		previous_chunk = chunk
		warmed = loaded
		initial_objects = objects
		step_us = []
		cpu_us = 0
		wait_us = 0
		physics_nodes = 0
		physics_meshes = 0
		area_events = 0

var trace := FrameTrace.new()

func start_trace() -> void:
	Engine.set_meta(&"havenline_frame_waits", trace.waits)
	trace.field = field
	if OS.get_name() == "Linux" and FileAccess.file_exists("/proc/thread-self/schedstat"):
		trace.sched = FileAccess.open("/proc/thread-self/schedstat", FileAccess.READ)
	var warmer = field.get_node_or_null("BootWarmup")
	trace.warmed = warmer.warmed.size() if warmer else 0
	trace.previous_chunk = field.world_landscape.center_chunk
	trace.initial_objects = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	for area in field.find_children("*", "Area3D", true, false): trace.observe_area(area)
	node_added.connect(trace.on_node)
	physics_frame.connect(trace.physics_begin)
	process_frame.connect(trace.process_begin)

func finish_trace(result: Dictionary) -> void:
	Engine.remove_meta(&"havenline_frame_waits")
	var ranked := trace.rows.duplicate()
	ranked.sort_custom(func(a,b): return a.physics_ms > b.physics_ms)
	result.frame_timing_source = "SceneTree physics_frame to process_frame (per-step max), process_frame to frame_post_draw; engine monitors are rolling maxima. Allocation and GC event counts unavailable."
	result.frame_trace = trace.rows
	result.top_physics_frames = ranked.slice(0,10)
	node_added.disconnect(trace.on_node)
	physics_frame.disconnect(trace.physics_begin)
	process_frame.disconnect(trace.process_begin)
	trace.field = null

var field
var ordinal: int
var route := {}
var peaks := {}
var intervals: Array[float] = []
var first_position: Vector3
var offer: String
var unit: String
var payment_before: int
var finger := Vector2(140,340)

func _initialize() -> void:
	run.call_deferred()

func argument(key: String) -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with(key + "="):
			return arg.trim_prefix(key + "=")
	return ""

func stop(message: String) -> void:
	push_error(message)
	quit(1)

func stage(at: Vector3) -> void:
	field.actor.global_position = at
	field.actor.velocity = Vector3.ZERO
	field.previous_dry_position = at

func steer(pressed: bool) -> void:
	var touch := InputEventScreenTouch.new()
	touch.index = 0
	touch.pressed = pressed
	touch.position = finger
	root.push_input(touch, true)
	if pressed:
		var drag := InputEventScreenDrag.new()
		drag.index = 0
		drag.position = finger + Vector2(82,0)
		root.push_input(drag, true)

func position_for_payment() -> void:
	var book = field.inventory
	var definition := Registry.by_ordinal(ordinal)
	for id: String in definition.offers():
		var candidate: String = definition.call("purchase_key",id) if definition.has_method("purchase_key") else id
		if not book.offer_open(candidate): continue
		for kind in book.remaining(candidate):
			if book.remaining(candidate)[kind] > 0 and kind in ["wood","stone","meat"]:
				offer = candidate
				unit = kind
				break
		if not offer.is_empty(): break
	if offer.is_empty(): return
	var receiver = field.carry.receivers.get(offer, field.offer_floors.get(offer))
	if not receiver: return
	stage(receiver.global_position)
	payment_before = book.paid[offer][unit]
	route.carry = field.carry.pickup("perf-" + unit, unit, field.actor.position)
	# Exercise the ordinary receiver, including its dwell, flight and landing.
	var receiver_us := 0
	var carry_us := 0
	for tick in 95:
		var start := Time.get_ticks_usec()
		field._step_receivers()
		var handed_off := Time.get_ticks_usec()
		field.carry.advance(STEP)
		receiver_us += handed_off - start
		carry_us += Time.get_ticks_usec() - handed_off
	trace.waits.append({"site":"payment.receiver_95_steps","elapsed_ms":receiver_us / 1000.0})
	trace.waits.append({"site":"payment.carry_95_steps","elapsed_ms":carry_us / 1000.0})
	route.payment = book.paid[offer][unit] > payment_before

func settle_harvest_points() -> void:
	var tree = field.resource_tree
	var rock = field.resource_rock
	for tick in 360:
		if tree.phase == "rooted" and tree.cooldown <= 0.0 and rock.phase == "seated" and rock.cooldown <= 0.0:
			return
		field.step_tree(STEP)
		rock.advance(STEP)
		field.lifecycle.advance(STEP)

func stock_automation() -> void:
	var belts = field.settlement_loop.conveyors
	belts.refresh_paths()
	if field.counter.active:
		if field.counter.queue.is_empty(): field.counter._admit()
		route.counter = not field.counter.queue.is_empty()
	else:
		route.counter = "locked at this start"
	route.conveyor = "locked at this start"
	for lane in ["meat","wood","stone"]:
		if not belts.line_live(lane): continue
		route.conveyor = false
		var token := "perf-shelf-" + str(lane)
		if field.inventory.collect(token, lane):
			field.inventory.deposit(lane)
		field.carry.sync()
		for tick in 24:
			field.carry.advance(STEP)
			belts.advance(STEP)
			if field.inventory.settlement.line_load[lane] > 0:
				route.conveyor = true
				return

func exercise_raid() -> void:
	var raids = field.encounters.raids
	if ordinal == 1:
		route.raid = "disabled in L1"
		return
	if not field.inventory.complete("watchtower"):
		# L2 begins before the tower. Pay its published bill to arm the real director.
		if not field.inventory.offer_open("watchtower"):
			route.raid = false
			return
		for kind in field.inventory.remaining("watchtower"):
			var due: int = field.inventory.remaining("watchtower")[kind]
			for i in due: field.inventory.collect("perf-tower-%s-%d" % [kind,i],kind)
			if due > 0 and not field.inventory.payment("watchtower",kind,false,due):
				route.raid = false
				return
		field._finish_player_purchase("watchtower")
	# The software-GL job runs this script against the comparison checkout as
	# well as this one. That checkout still uses the timed director.
	if raids.has_method("drive_profile_spawn"):
		# Spec §2: the live route is the pressure scheduler. Stand far enough
		# from the gate ring that a real spawn clears the player and the camera,
		# then bring the next group due and step the same advance() the camp uses.
		# Step the scheduler from outside the gate ring, then put the player and
		# camera back before the physics step. Leaving them at the far point
		# sweeps the body across the camp for one broadphase pass and, a few
		# frames later, rebuilds the landscape chunk under the new feet.
		var parked_actor: Vector3 = field.actor.global_position
		var parked_camera: Vector3 = field.camera.global_position
		var parked_dry: Vector3 = field.previous_dry_position
		var away := Vector3(140, 0, 140)
		stage(away)
		field.camera.global_position = away + Vector3(0, 12, 8)
		field.camera.force_update_transform()
		field.encounters.rng.seed = 30841
		route.raid = raids.drive_profile_spawn()
		stage(parked_actor)
		field.camera.global_position = parked_camera
		field.camera.force_update_transform()
		field.previous_dry_position = parked_dry
		return
	var gate_origin: Vector3 = field.gates[0].global_position
	stage(gate_origin + Vector3(0, 0, 35))
	# Keep the original viewpoint when the real director can use it. In the
	# compact camp this viewpoint can occupy the only commissioned raid side.
	# Try dry scouting spots instead of changing spawn distances or forcing a wave.
	if raids.clock.phase == "quiet" and (not raids._camp_unattended() or raids._pick_entrance().is_empty()):
		var found := false
		for offset: Vector3 in [Vector3(-35, 0, 0), Vector3(35, 0, 0), Vector3(0, 0, -45), Vector3(-35, 0, 20)]:
			var at: Vector3 = gate_origin + offset
			if not field.field_env.travel_clear(at, at, field.layout.actor_radius):
				continue
			stage(at)
			if raids._camp_unattended() and not raids._pick_entrance().is_empty():
				found = true
				break
		if not found:
			route.raid = false
			return
	var already_attacking: bool = raids.clock.phase == "attack"
	var started_before: int = raids.clock.raids_started
	# Move the saved clock through warning and attack without a 25-minute idle render.
	if raids.clock.phase == "quiet":
		raids.advance(raids.clock.seconds_left + STEP)
	if raids.clock.phase == "warning":
		raids.advance(raids.clock.seconds_left + STEP)
	var raiders: int = field.enemies.filter(func(e): return e.raid_member and e.hp > 0).size()
	route.raid = raids.clock.phase == "attack" and (raiders > 0 if already_attacking
		else raids.clock.raids_started == started_before + 1 and raiders >= raids.WAVE_LIMIT)

# The paid L1 fixture already contains three moving loads. Observe a subsequent
# dispatch debit and the progress of that specific flight, not just a loaded belt.
func paid_camp(preset_index: int, fixed_seed: int, source_version: int) -> void:
	const DRAWN_FRAMES := 16
	var book = field.inventory
	var journal: Dictionary = book.settlement
	var loop = field.settlement_loop
	var belts = loop.conveyors
	var counter = field.counter
	var loaded_version := int(book.snapshot().version)
	if source_version!=17 or loaded_version!=18 or ordinal != 1 or not book.complete("supply_conveyors") or not book.complete("meal_conveyor"):
		stop("Paid-camp route needs the migrated L1 fixture with both conveyor receipts")
		return
	field.graphics.set_preset(preset_index)
	for i in 6: await RenderingServer.frame_post_draw
	if not counter.active:
		stop("Paid-camp customer counter is inactive")
		return
	stage(counter.service_point.global_position)
	if counter.queue.is_empty(): counter._admit()
	if counter.queue.is_empty():
		stop("Paid-camp counter did not admit a customer")
		return
	var visitor: Node3D = counter.queue[0].body
	var guest_start := visitor.global_position
	var order_id := int(counter.queue[0].order)
	var served_before := int(journal.served)
	var camera_start: Vector3 = field.camera.global_position
	var size_before: float = field.camera.size
	var proof := {
		"source_version":source_version, "loaded_version":loaded_version,
		"lane":"", "stock_before":0, "stock_after":0, "flight_progress":0.0,
		"customer_order":order_id, "customer_travel_m":0.0, "served_before":served_before,
		"moving_flight_draws":0, "active_queue_draws":0
	}
	# A raw lane can complete a short trip between sampled frames. Keep
	# evidence for each newly debited flight independently rather than
	# letting the first debit suppress a later, visible flight.
	var observed_flights := {}
	var chosen_flight: Dictionary = {}
	start_trace()
	var previous := Time.get_ticks_usec()
	for frame in DRAWN_FRAMES:
		if frame==5:
			stage(field.depot.apron.global_position)
			field.set_zoom_ratio(1.5)
		elif frame == 7:
			# The square camp puts the saw outfeed outside the unload view
			# on portrait screens. Visit a fixed point beside the conveyor,
			# independent of dispatch timing and the moving cargo itself.
			var outfeed: Vector3 = belts._sample("wood", 0.24)
			stage(Vector3(outfeed.x, 0.0, outfeed.z + 1.25))
		elif frame == 10:
			stage(field.depot.apron.global_position)
		# Run the same simulation interval irrespective of software-renderer fps.
		# Shipments advance from real stock through normal dispatch and arrival.
		for tick in 12:
			var stock: Dictionary = book.stored.duplicate()
			var in_flight: Dictionary = journal.line_load.duplicate()
			loop.advance_unattended(.1)
			for lane in ["wood","stone","meat"]:
				var progress := float(journal.line_progress[lane])
				if observed_flights.has(lane):
					var existing: Dictionary = observed_flights[lane]
					if journal.line_load[lane] == 0 or progress < float(existing.flight_progress):
						observed_flights.erase(lane)
					else:
						existing.flight_progress = progress
				if in_flight[lane] == 0 and journal.line_load[lane] == 1 and int(stock[lane]) - int(book.stored[lane]) == 1:
					observed_flights[lane] = {
						"lane": lane, "stock_before": int(stock[lane]), "stock_after": int(book.stored[lane]),
						"flight_progress": progress, "moving_flight_draws": 0, "last_draw_progress": 0.0,
					}
			# Fixed-step proof must advance normal gate automation alongside
			# its customers; actual rendered frames alone only advance 0.27 s.
			# The new west route waits for the leaves to clear before entering.
			if field.has_method("step_technical_gates"):
				field.step_technical_gates(.1)
			counter.advance(.1)
			if is_instance_valid(visitor): proof.customer_travel_m=maxf(proof.customer_travel_m,guest_start.distance_to(visitor.global_position))
		await RenderingServer.frame_post_draw
		trace.record(frame, "camera" if frame == 5 else "paid-camp")
		if not counter.queue.is_empty(): proof.active_queue_draws+=1
		for lane: String in observed_flights.keys():
			var flight: Dictionary = observed_flights[lane]
			var progress := float(journal.line_progress[lane])
			if journal.line_load[lane] == 0 or progress < float(flight.flight_progress):
				observed_flights.erase(lane)
				continue
			var cargo: Node3D = belts.goods.get(lane)
			if not is_instance_valid(cargo) or not cargo.is_visible_in_tree() or not field.camera.is_position_in_frustum(cargo.global_position):
				continue
			if progress <= float(flight.last_draw_progress) or progress >= 1.0:
				continue
			flight.flight_progress = progress
			flight.last_draw_progress = progress
			flight.moving_flight_draws += 1
			if chosen_flight.is_empty() or int(flight.moving_flight_draws) > int(chosen_flight.moving_flight_draws):
				chosen_flight = flight.duplicate()
		var now := Time.get_ticks_usec()
		intervals.append(float(now-previous)/1000.0)
		previous=now
		for metric in MONITORS:
			var value := Performance.get_monitor(MONITORS[metric])
			if metric in ["process_ms","physics_process_ms"]: value*=1000.0
			peaks[metric]=maxf(peaks.get(metric,0.0),value)
	if not chosen_flight.is_empty():
		for key in ["lane", "stock_before", "stock_after", "flight_progress", "moving_flight_draws"]:
			proof[key] = chosen_flight[key]
	proof.served_after=int(journal.served)
	proof.camera_travel_m=camera_start.distance_to(field.camera.global_position)
	proof.camera_zoom_before=size_before
	proof.camera_zoom_after=field.camera.size
	route.counter=proof.active_queue_draws>0 and proof.customer_travel_m>.02 and proof.served_after>served_before
	route.conveyor=not proof.lane.is_empty() and proof.flight_progress>0.0 and proof.moving_flight_draws>0
	route.camera=proof.camera_travel_m>.02 and not is_equal_approx(size_before,field.camera.size)
	intervals.sort()
	for q in [50,95,99,100]:
		var name := "wall_max_ms" if q==100 else "wall_p%d_ms"%q
		peaks[name]=intervals[ceili(intervals.size()*q/100.0)-1]
	var result := {"scenario":"paid-camp","ordinal":ordinal,"preset":field.graphics.preset_name(),
		"width":root.size.x,"height":root.size.y,"renderer":RenderingServer.get_video_adapter_name(),
		"seed":fixed_seed,"route":route,"evidence":proof,"metrics":peaks,"rendered_frames":DRAWN_FRAMES}
	finish_trace(result)
	print("PERF_SAMPLE ",JSON.stringify(result))
	var valid: bool = not false in route.values() and peaks.draw_calls>0 and peaks.primitives>0 and not field.persist_blocked
	if not valid:
		stop("Paid-camp gameplay receipts or real renderer counters are missing")
		return
	# Use the shipping close callback to flush live saves and stop simulation
	# before releasing the field. The callback owns the successful process exit.
	field.set_physics_process(false)
	await preload("res://tests/lifecycle_test_profile.gd").drain_field_audio(self,field)
	field.get_window().close_requested.emit()

func step_opening_frame(frame: int, previous_mine: float, camera_start: Vector3) -> void:
	match frame:
		0: steer(true)
		8:
			steer(false)
			route.walk = first_position.distance_to(field.actor.global_position) > .02
			var tree = field.resource_tree
			stage(tree.global_position + Vector3.RIGHT * 1.25)
			route.chop = tree.strike(tree.TREE_ID, tree.last_sequence+1, field.actor.global_position, Vector3.LEFT)
		16:
			var rock = field.resource_rock
			stage(rock.global_position + Vector3.RIGHT * 1.25)
			var scheduled_mine: bool = rock.strike(rock.ROCK_ID, rock.last_sequence+1, field.actor.global_position, Vector3.LEFT)
			# The live orbit may have already mined this bank during the
			# measured approach, putting this follow-up strike on cooldown.
			var recorded_mine: bool = rock.get_meta(field.context.LAST_GATHER_HIT, -INF) > previous_mine
			route.mine = scheduled_mine or recorded_mine
		OPENING_PAYMENT_FRAME: position_for_payment()
		32: stock_automation()
		40: exercise_raid()
		48:
			var old_size: float = field.camera.size
			field.set_zoom_ratio(1.5)
			route.camera = (camera_start.distance_to(field.camera.global_position) > .02
				and not is_equal_approx(old_size, field.camera.size))

func run() -> void:
	if "--list-levels" in OS.get_cmdline_user_args():
		var levels := []
		for i in Registry.WORLD_01.size():
			if Registry.by_ordinal(i+1) == null:
				stop("Invalid campaign registry entry %d" % (i+1))
				return
			levels.append(i+1)
		print("PERF_LEVELS ",JSON.stringify(levels))
		quit()
		return
	ordinal = int(argument("--ordinal"))
	var preset := argument("--preset")
	var index := Quality.PRESET_NAMES.find(preset)
	var fixed_seed := int(argument("--seed"))
	var guard := Profile.new()
	if not guard.configure(OS.get_cmdline_user_args()) or Registry.by_ordinal(ordinal) == null or index < 0:
		stop("Invalid profile, ordinal or graphics preset")
		return
	if DisplayServer.get_name() == "headless":
		stop("Per-level rendering metrics require a real GL context")
		return
	var is_paid := "--paid-camp" in OS.get_cmdline_user_args() or argument("--scenario")=="paid-camp"
	var source_version := 0
	if is_paid:
		var store_path := argument("--l1-disposable-profile").path_join(preload("res://field_save.gd").PRIMARY)
		var envelope: Variant = JSON.parse_string(FileAccess.get_file_as_string(store_path))
		if not envelope is Dictionary or not envelope.get("payload") is String or envelope.payload.sha256_text()!=envelope.get("sha256"):
			stop("Paid-camp profile is missing its checksummed fixture payload")
			return
		var payload: Variant = JSON.parse_string(envelope.payload)
		if payload is Dictionary: source_version=int(payload.get("version",0))
	seed(fixed_seed)
	field = Field.instantiate()
	root.add_child(field)
	if field.persist_blocked or field.inventory.settlement.level != ordinal:
		stop("The field did not load its requested level fixture")
		return
	field.encounters.rng.seed = fixed_seed
	if is_paid:
		await paid_camp(index, fixed_seed, source_version)
		return
	if ordinal == 1:
		# Fresh boot randomizes the opening pack; respawn it from this run's fixed seed.
		for wolf in field.enemies.duplicate(): field.encounters._remove(wolf)
		field.encounters.launch(false)
	field.graphics.set_preset(index)
	for i in 12: await RenderingServer.frame_post_draw
	if ordinal > 1: settle_harvest_points()
	first_position = field.actor.global_position
	var previous_mine: float = field.resource_rock.get_meta(field.context.LAST_GATHER_HIT, -INF)
	var camera_start: Vector3 = field.camera.global_position
	start_trace()
	var previous := Time.get_ticks_usec()
	for frame in FRAMES:
		step_opening_frame(frame, previous_mine, camera_start)
		await RenderingServer.frame_post_draw
		trace.record(frame, {0:"walk",8:"chop",16:"mine",24:"payment",32:"automation",40:"raid",48:"zoom"}.get(frame, "advance"))
		var now := Time.get_ticks_usec()
		intervals.append(float(now - previous) / 1000.)
		previous = now
		for metric in MONITORS:
			var value := Performance.get_monitor(MONITORS[metric])
			if metric in ["process_ms","physics_process_ms"]: value *= 1000.
			peaks[metric] = maxf(peaks.get(metric,0.), value)
	intervals.sort()
	for q in [50,95,99,100]:
		var name := "wall_max_ms" if q == 100 else "wall_p%d_ms" % q
		peaks[name] = intervals[ceili(intervals.size() * q / 100.) - 1]
	var result := {"ordinal":ordinal, "preset":field.graphics.preset_name(), "width":root.size.x,
		"height":root.size.y, "renderer":RenderingServer.get_video_adapter_name(), "seed":fixed_seed,
		"route":route, "metrics":peaks, "rendered_frames":FRAMES}
	finish_trace(result)
	print("PERF_SAMPLE ", JSON.stringify(result))
	var valid := route.has_all(["walk","chop","mine","carry","payment","camera","counter","conveyor","raid"])
	valid = valid and not false in route.values() and peaks.draw_calls > 0 and peaks.primitives > 0
	if not valid:
		stop("Rendering counters or route receipts are missing")
		return
	field.set_physics_process(false)
	await preload("res://tests/lifecycle_test_profile.gd").drain_field_audio(self,field)
	field.get_window().close_requested.emit()
