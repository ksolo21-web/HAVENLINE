extends SceneTree

# Isolate input ownership from the durable transaction (covered by qa_new_player_to_l2).
const CompletionSession := preload("res://tests/support/level_complete_session.gd")

class TestCompletion extends "res://field_level_complete.gd":
	# Keep the real ceremony copy; only readiness is fixed for these input cases.
	var offline_presses := 0
	func _ready_to_accept(_accept_transport_retry := false) -> bool: return confirmed
	func press_offline() -> bool:
		offline_presses += 1
		return true

class TestLoop extends "res://field_settlement_loop.gd":
	var earned := true
	var entries := 0
	func ready() -> bool: return earned
	func can_transact() -> bool: return false
	func sync() -> void:
		super.sync()
		completion.request = {"level": int(world.inventory.settlement.level)}
		completion.confirmed = earned
		completion._present()
	func enter_next_level() -> bool:
		if not earned: return false
		entries += 1
		earned = false
		sync()
		return true

class Hud extends Control:
	var level_continue := Button.new()
	var level_continue_offline := Button.new()
	var level_complete_compact := false
	func present_level_complete(_status, _items, _test_label, action: String, enabled: bool, _teaser, show_offline: bool) -> void:
		level_continue.text = action
		level_continue.disabled = not enabled
		level_continue.visible = not action.is_empty()
		level_continue_offline.visible = show_offline
	func settlement_status(_journal, _progress): pass
	func reflow(): pass

var loop := TestLoop.new()
var hud := Hud.new()
var failures := 0
var count := 0

func check(label: String, ok: bool) -> void:
	count += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)

func touch(at: Vector2, pressed: bool, index := 1) -> bool:
	var event := InputEventScreenTouch.new()
	event.position = at
	event.index = index
	event.pressed = pressed
	return loop.handle_input(event)

func drag(at: Vector2) -> bool:
	var event := InputEventScreenDrag.new()
	event.position = at
	event.index = 1
	return loop.handle_input(event)

func reset() -> void:
	loop.entries = 0
	loop.earned = false
	loop.sync()
	loop.earned = true
	loop.sync()

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	root.add_child(hud)
	hud.add_child(hud.level_continue)
	hud.add_child(hud.level_continue_offline)
	hud.level_continue.size = Vector2(190, 90)
	hud.level_continue_offline.position = Vector2(240, 0)
	hud.level_continue_offline.size = hud.level_continue.size
	hud.level_continue.hide()
	hud.level_continue_offline.hide()
	root.add_child(loop)
	loop.world = {"inventory":{"settlement":{"level":1}}, "opening_hud":hud,
		"simulation_time":0.0, "persist_blocked":false, "touch_id":-1}
	loop.completion = TestCompletion.new()
	loop.add_child(loop.completion)
	loop.completion.world = loop.world
	loop.completion.backend = CompletionSession.Backend.new()
	hud.level_continue.visibility_changed.connect(loop._track_continue_visibility)
	for level in range(1,4):
		loop.world.inventory.settlement.level = level
		loop.sync()
		check("visible Continue names level %d" % (level+1), hud.level_continue.text == "Continue to Level %d" % (level+1))
	var inside := hud.level_continue.get_global_rect().get_center()
	var outside := inside + Vector2(250, 0)
	reset()
	touch(inside, true)
	loop.world.simulation_time += 0.5
	touch(inside, false)
	check("early press cannot mature into a tap", loop.entries == 0)
	reset()
	loop.world.simulation_time += 0.5
	touch(inside, true)
	check("press alone cannot enter", loop.entries == 0)
	drag(outside)
	drag(inside)
	touch(inside, false)
	check("drag away and back cancels", loop.entries == 0)
	reset()
	check("movement owns outside press", not touch(outside, true))
	for tick in 600:
		loop.world.simulation_time += 1.0/60.0
		drag(inside)
	touch(inside, false)
	check("crossing during ten seconds of movement cannot enter", loop.entries == 0)
	hud.level_continue.disabled = true
	touch(inside, true)
	hud.level_continue.disabled = false
	touch(inside, false)
	check("a press while the ceremony disables Continue cannot confirm", loop.entries == 0)
	loop.world.touch_id = 1
	check("the walking finger keeps its ownership over Continue", not touch(inside, true))
	touch(inside, false)
	loop.world.touch_id = -1
	touch(inside, true)
	touch(inside, false, 2)
	check("different finger cannot confirm", loop.entries == 0)
	touch(inside, false)
	touch(inside, false)
	check("intentional tap enters exactly once", loop.entries == 1)
	reset()
	loop.world.simulation_time += 0.5
	hud.level_continue_offline.show()
	touch(inside, true)
	touch(inside, false)
	check("the visible offline action leaves the normal Continue tap with Continue",
		loop.entries == 1 and loop.completion.offline_presses == 0)
	print("Continue input: %d/%d" % [count-failures,count])
	loop.free()
	hud.free()
	quit(int(failures > 0))
