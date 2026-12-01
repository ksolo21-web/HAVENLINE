extends SceneTree
## 0.10.11 regression for Warden's 0.10.9 G1 (official_test_truck run 7,
## "snow_truck payment from approach" x4 then cascade).
## Root cause: the worker commit renamed the stage over PRIMARY and only then
## recorded its sha; a main-thread disk_revision_changed() in that gap saw this
## process's own save as a foreign writer -> ERR_BUSY -> persist_blocked, carry
## paused, and every later payment failed. This suite parks a worker commit
## inside that exact gap (field_save.publish_probe) and checks the main thread
## does not block the field.
const Store = preload("res://field_save.gd")
const Inventory = preload("res://field_inventory.gd")
const Progress = preload("res://field_progression.gd")
const HOLD_MS := 150
var failures: Array[String] = []

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failures.append(label)

func _initialize() -> void:
	if not preload("res://opening_save.gd").new().configure(OS.get_cmdline_user_args()):
		quit(4)
		return
	run.call_deferred()

## Arms the store so its next publish parks inside the rename->sha gap.
func park_next_publish(store) -> Semaphore:
	var in_gap := Semaphore.new()
	var fired := [false]
	store.publish_probe = func():
		if fired[0]: return
		fired[0] = true
		in_gap.post()
		OS.delay_msec(HOLD_MS)
	return in_gap

func wait_in_gap(in_gap: Semaphore) -> bool:
	var until := Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < until:
		if in_gap.try_wait(): return true
		OS.delay_msec(1)
	return false

func run() -> void:
	var args := OS.get_cmdline_user_args()
	# 1. Store level: own in-flight publish is not a foreign writer.
	var store := Store.new()
	check(store.configure(args), "disposable profile configured")
	var live := Inventory.new()
	live.configure(Progress.offers())
	store.load_into(live)
	live.collect("race-wood-0", "wood")
	check(store.commit(live) == OK and not store.revision.is_empty(), "first commit publishes a revision")
	var s := Store.SaveScheduler.new()
	s.configure(store)
	live.collect("race-wood-1", "wood")
	s.request()
	var in_gap := park_next_publish(store)
	s.poll(func(): return {"costs": live.configured_costs.duplicate(true), "state": live.snapshot().duplicate(true)})
	check(s.busy(), "a worker commit is in flight")
	check(wait_in_gap(in_gap), "worker reached the rename->sha publish gap")
	var t0 := Time.get_ticks_msec()
	var changed: bool = store.disk_revision_changed()
	var waited := Time.get_ticks_msec() - t0
	check(not changed, "own in-flight publish is not reported as a foreign writer")
	check(waited >= HOLD_MS / 2, "the check waited for the publish to finish (%d ms)" % waited)
	var out := s.flush(func(): return {"costs": live.configured_costs.duplicate(true), "state": live.snapshot().duplicate(true)})
	check(out.get("result", OK) == OK, "parked commit still succeeds")
	store.publish_probe = Callable()
	# A real foreign writer is still detected.
	var other := Store.new()
	other.configure(args)
	var other_inv := Inventory.new()
	other_inv.configure(Progress.offers())
	other.load_into(other_inv)
	other_inv.collect("foreign-wood", "wood")
	check(other.commit(other_inv) == OK and store.disk_revision_changed(), "a foreign writer is still detected")
	# 2. Field level (the official_test_truck path): an inventory change landing in
	# the gap must not set persist_blocked or pause the carry.
	DirAccess.remove_absolute(store.directory.path_join(Store.PRIMARY))
	var field: Node3D = load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	for i in 6: await physics_frame
	check(not field.persist_blocked, "fresh camp boots")
	field.inventory.collect("race-field-0", "wood")
	field._inventory_changed()
	field.flush_saves()
	check(not field.persist_blocked and not field.field_save.revision.is_empty(), "field published a first revision")
	field.inventory.collect("race-field-1", "wood")
	field.save_scheduler.request()
	field.save_scheduler.last_start_msec = -1000000
	var field_gap := park_next_publish(field.field_save)
	field.save_scheduler.poll(field._capture_save)
	check(field.save_scheduler.busy() and wait_in_gap(field_gap), "field worker commit parked in the publish gap")
	field.inventory.collect("race-field-2", "wood")
	field._inventory_changed()
	check(not field.persist_blocked, "an inventory change during the field's own publish keeps saving")
	check(field.carry.is_physics_processing(), "carry keeps running (payments can land)")
	field.flush_saves()
	field.field_save.publish_probe = Callable()
	check(not field.persist_blocked, "flush after the race succeeds")
	var saved := Inventory.new()
	saved.configure(Progress.offers())
	check(field.field_save.load_into(saved) == OK and saved.collected.has("race-field-2"), "newest state reached the journal")
	field.queue_free()
	for i in 3: await process_frame
	quit(0 if failures.is_empty() else 1)
