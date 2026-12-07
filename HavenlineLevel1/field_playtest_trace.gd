extends Node
## Opt-in device diagnostic. Retain only timing, counts and authored gameplay labels.
var field
var worst: Array[Dictionary] = []
var last_draw := 0
var frame := 0
var draw_start := 0
var physics_start := 0
var physics_usec := 0
var steps := 0

func _ready() -> void:
	print("PLAYTEST_FRAME_TRACE enabled; pause the app to emit PLAYTEST_SLOWEST_FRAMES")
	field = get_parent()
	get_tree().physics_frame.connect(begin_step)
	get_tree().process_frame.connect(begin_process)
	RenderingServer.frame_post_draw.connect(end_draw)

func begin_step() -> void:
	var now := Time.get_ticks_usec()
	if physics_start: physics_usec += now - physics_start
	physics_start = now
	steps += 1

func begin_process() -> void:
	draw_start = Time.get_ticks_usec()
	if physics_start: physics_usec += draw_start - physics_start
	physics_start = 0

func end_draw() -> void:
	var now := Time.get_ticks_usec()
	if last_draw and (worst.size() < 20 or now-last_draw > int(worst.back().wall_us)):
		var event: String = field.events.back().event if not field.events.is_empty() else ""
		worst.append({"frame":frame,"wall_us":now-last_draw,"physics_us":physics_usec,
			"process_draw_us":now-draw_start,"steps":steps,"offer":field.next_project,
			"action":field.character_motion.action,"context":field.context.descriptor.get("kind",""),
			"latest_event":event,"flights":field.carry.flights.size(),"live_trees":field.trees.size(),
			"live_banks":field.rocks.size()})
		worst.sort_custom(func(a,b):return a.wall_us>b.wall_us)
		if worst.size()>20: worst.pop_back()
	frame += 1
	last_draw = now
	physics_usec = 0
	steps = 0

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_EXIT_TREE] and not worst.is_empty():
		print("PLAYTEST_SLOWEST_FRAMES ",JSON.stringify(worst))
		last_draw = 0
