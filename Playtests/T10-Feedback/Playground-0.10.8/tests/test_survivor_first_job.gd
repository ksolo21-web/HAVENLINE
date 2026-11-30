extends SceneTree
## 0.10.8 regression for item 7 (Compass U2): first job on the recruit frame,
## nearest candidate with list-order ties, same-frame retry, assist_follow
## fallback (never a far field pine) with 0.5 s re-checks, never waiting_storage.
const Survivor = preload("res://field_survivor.gd")
const Tuning = preload("res://field_progression.gd")
var failures: Array[String] = []
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failures.append(label)

class FakeWorld extends Node3D:
	var barks: Array = []
	var actor := Node3D.new()
	func _combat_number(_at: Vector3, message: String, _c: Color, _t: Node3D = null, _l := 1.0) -> void: barks.append(message)

## Survivor with the world-facing probes replaced by a scripted camp.
class Probe extends Survivor:
	var offers := {}       # duty -> Vector3 target
	var refuse := []       # duties whose commit fails this frame
	var field_job := ""    # phase _start_field_job lands in
	var committed: Array = []
	func _probe_repair() -> Vector3: return offers.get("repair", Vector3.INF)
	func _probe_assistance() -> bool: return offers.has("assist")
	func _shelf_apron() -> Vector3: return offers.get("assist", Vector3.INF)
	func _next_supply() -> String: return "stone" if offers.has("feed") else ""
	func _supply_apron(kind: String) -> Vector3: return offers.get("feed", Vector3.INF) if kind == "stone" else offers.get("collect", Vector3.INF)
	func _probe_output() -> String: return "wood" if offers.has("collect") else ""
	func _can_deliver_counter() -> bool: return offers.has("serve")
	func _can_fetch_meal() -> bool: return false
	func _counter_apron() -> Vector3: return offers.get("serve", Vector3.INF)
	func _probe_tree(_feet: Vector3) -> Node3D:
		if not offers.has("wood"): return null
		var n := Node3D.new()
		world.add_child(n)
		n.global_position = offers.wood
		return n
	func _commit_first_job(c: Dictionary) -> bool:
		if c.duty in refuse: return false
		committed.append(c.duty)
		phase = "job_" + String(c.duty)
		route.assign([c.target])
		return true
	func _start_field_job() -> void:
		phase = field_job if not field_job.is_empty() else "waiting_storage"
	func _walk(destination: Vector3, dt: float, _carrying := false) -> bool:
		actor.global_position = actor.global_position.move_toward(destination, 3.6 * dt)
		return actor.global_position.distance_to(destination) < .01

func make(world: FakeWorld) -> Probe:
	var s := Probe.new()
	s.world = world
	s.actor = Node3D.new()
	world.add_child(s)
	world.add_child(s.actor)
	s.phase = "waiting_rescue"
	return s

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var world := FakeWorld.new()
	root.add_child(world)
	world.add_child(world.actor)
	check(Survivor.SURVIVOR_FIRST_JOB_ORDER == ["repair","assist","feed","collect","serve","wood"] and Survivor.SURVIVOR_FIRST_JOB_TREE_RADIUS == 6.0 and Survivor.SURVIVOR_FIRST_JOB_TIE_METRES == .5 and Survivor.SURVIVOR_ASSIST_FOLLOW_DISTANCE == 2.0 and Survivor.SURVIVOR_RETARGET_SECONDS == .5, "U2 constants")
	# (b) nearest candidate wins.
	var s := make(world)
	s.offers = {"assist": Vector3(4, 0, 0), "feed": Vector3(2, 0, 0), "wood": Vector3(0, 0, 5)}
	s._begin_first_job()
	print("candidates: %s" % [s.last_first_job_candidates.map(func(c): return "%s@%.2f" % [c.duty, c.distance])])
	check(s.first_job_duty == "feed" and s.phase == "job_feed", "nearest candidate chosen (feed at 2 m)")
	check(world.barks.has("Got it!"), "'Got it!' bark on the recruit frame")
	check(not s.route.is_empty() and not s.phase in ["waiting_rescue", "waiting_storage", "idle"], "recruit frame ends moving with a route")
	# Tie within 0.5 m: list order.
	s = make(world)
	s.offers = {"collect": Vector3(2.0, 0, 0), "assist": Vector3(0, 0, 2.4)}
	s._begin_first_job()
	check(s.first_job_duty == "assist", "tie within 0.5 m goes to the earlier duty (assist before collect)")
	s = make(world)
	s.offers = {"collect": Vector3(2.0, 0, 0), "assist": Vector3(0, 0, 2.6)}
	s._begin_first_job()
	check(s.first_job_duty == "collect", "0.6 m apart is not a tie (nearest wins)")
	# Commit failure: next candidate in the same frame.
	s = make(world)
	s.offers = {"feed": Vector3(1, 0, 0), "wood": Vector3(3, 0, 0)}
	s.refuse = ["feed"]
	s._begin_first_job()
	check(s.first_job_duty == "wood" and s.committed == ["wood"], "failed commit retries the next candidate in the same frame")
	# Tree beyond 6 m is not a candidate (probe radius) -> field job.
	s = make(world)
	s.field_job = "to_tree"
	s._begin_first_job()
	check(s.first_job_duty == "assist_follow" and s.phase == "assist_follow", "no nearby task: follows the player, never the long field job (%s)" % s.phase)
	# (c) nothing at all: assist_follow, never waiting_storage, re-check every 0.5 s.
	s = make(world)
	s._begin_first_job()
	check(s.phase == "assist_follow", "nothing qualifies: assist_follow within the same frame")
	world.actor.global_position = Vector3(6, 0, 0)
	var moved := false
	var start := s.actor.global_position
	var waited := 0.0
	var t := 0.0
	var switched_at := -1.0
	while t < 3.0:
		if t >= 1.2 and not s.offers.has("serve"): s.offers["serve"] = Vector3(1, 0, 1)
		s._advance_tasks(1.0 / 60.0)
		t += 1.0 / 60.0
		if s.phase.begins_with("waiting_"): waited += 1.0 / 60.0
		if s.actor.global_position.distance_to(start) > .05 and t <= .25: moved = true
		if s.phase == "job_serve":
			switched_at = t
			break
	check(moved, "follower moves > 0.05 m within 0.25 s")
	check(switched_at > 1.2 and switched_at <= 1.2 + .5 + 1e-3, "follower re-checks every 0.5 s (took the job %.2f s after it appeared)" % (switched_at - 1.2))
	check(waited == 0.0, "no time spent in waiting_* phases")
	check(s.assist_follow_point().distance_to(world.actor.global_position) > 1.99 and s.assist_follow_point().distance_to(world.actor.global_position) < 2.01, "follow point is 2 m behind the player")
	# Keep target until invalid; then retarget in the same frame.
	s = make(world)
	s.offers = {"feed": Vector3(1, 0, 0)}
	s._begin_first_job()
	s.offers["assist"] = Vector3(.2, 0, 0)
	s._keep_first_job()
	check(s.first_job_duty == "feed", "a nearer task appearing does not switch the committed job")
	s.phase = "waiting_storage"
	s._keep_first_job()
	check(s.phase != "waiting_storage" and s.first_job_duty == "assist", "entering waiting_storage retargets in the same frame")
	# Wiring in the real survivor.
	var src := FileAccess.get_file_as_string("res://field_survivor.gd")
	var rescue := src.substr(src.find('"waiting_rescue":'), 700)
	check(rescue.contains("_begin_first_job()") and not rescue.contains("if not _begin_outbound(): _start_field_job()"), "recruit frame calls _begin_first_job instead of the outbound chain")
	var replacement := src.substr(src.find("func _return_replacement"), 1200)
	check(replacement.contains("_begin_first_job()"), "re-bought survivor gets the same first-job rule")
	check(src.count("Survivor.new()") == 0, "survivor script never spawns a second survivor")
	print("SURVIVOR ", "OK" if failures.is_empty() else "FAILED %s" % [failures])
	quit(0 if failures.is_empty() else 1)
