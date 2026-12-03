extends SceneTree
## Fixed-step workload on the shipping field. Renderer counters are sampled after draw.
const Registry = preload("res://levels/level_registry.gd")
const Field = preload("res://field_opening.tscn")
const Profile = preload("res://opening_save.gd")
const Quality = preload("res://orbit_visual_quality.gd")
const STEP := 1.0 / 60.0
const FRAMES := 60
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
	for candidate in Registry.by_ordinal(ordinal).offers():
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
	for tick in 95:
		field._step_receivers()
		field.carry.advance(STEP)
	route.payment = book.paid[offer][unit] > payment_before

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
	stage(field.gates[0].global_position + Vector3(0,0,35))
	# Move the saved clock through warning and attack without a 25-minute idle render.
	if raids.clock.phase == "quiet": raids.advance(raids.clock.seconds_left + STEP)
	if raids.clock.phase == "warning": raids.advance(raids.clock.seconds_left + STEP)
	route.raid = raids.clock.phase == "attack" and field.enemies.any(func(e): return e.raid_member)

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
	seed(fixed_seed)
	field = Field.instantiate()
	root.add_child(field)
	if field.persist_blocked or field.inventory.settlement.level != ordinal:
		stop("The field did not load its requested level fixture")
		return
	field.encounters.rng.seed = fixed_seed
	if ordinal == 1:
		# Fresh boot randomizes the opening pack; respawn it from this run's fixed seed.
		for wolf in field.enemies.duplicate(): field.encounters._remove(wolf)
		field.encounters.launch(false)
	field.graphics.set_preset(index)
	for i in 12: await RenderingServer.frame_post_draw
	first_position = field.actor.global_position
	var camera_start: Vector3 = field.camera.global_position
	var previous := Time.get_ticks_usec()
	for frame in FRAMES:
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
				route.mine = rock.strike(rock.ROCK_ID, rock.last_sequence+1, field.actor.global_position, Vector3.LEFT)
			24: position_for_payment()
			32: stock_automation()
			40: exercise_raid()
			48:
				var old_size: float = field.camera.size
				field.set_zoom_ratio(1.5)
				route.camera = (camera_start.distance_to(field.camera.global_position) > .02
					and not is_equal_approx(old_size, field.camera.size))
		await RenderingServer.frame_post_draw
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
	print("PERF_SAMPLE ", JSON.stringify(result))
	var valid := route.has_all(["walk","chop","mine","carry","payment","camera","counter","conveyor","raid"])
	valid = valid and not false in route.values() and peaks.draw_calls > 0 and peaks.primitives > 0
	field.sound.stop_playback()
	field.queue_free()
	for i in 4: await process_frame
	if not valid:
		stop("Rendering counters or route receipts are missing")
		return
	quit()
