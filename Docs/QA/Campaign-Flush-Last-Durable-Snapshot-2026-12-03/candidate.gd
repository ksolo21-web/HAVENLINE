extends SceneTree

class Inventory:
	var state := {"paid": 35}
	func configure(_c: Dictionary) -> bool: return true
	func restore(s: Dictionary) -> bool:
		state = s.duplicate(true)
		return true

class Store:
	var committed_state := {"paid": 35}
	var failure_at: int
	var calls := 0
	func commit(copy: Inventory) -> int:
		calls += 1
		if calls == failure_at: return ERR_CANT_CREATE
		committed_state = copy.state.duplicate(true)
		return OK

class Carry:
	func set_physics_process(_a: bool): pass
	func cancel_transfers(): pass

var inventory := Inventory.new()
var carry := Carry.new()
var persist_blocked := false
var persist_error := ""
var last_good := {"paid": 35}
func _refresh_field(): pass

func _save_outcome(outcome: Dictionary) -> void :
	if outcome.is_empty(): return
	var result: int = outcome.result
	if result != OK:
		if persist_blocked: return
		persist_blocked = true
		inventory.restore(outcome.get("state", {}) if not outcome.get("state", {}).is_empty() else last_good)
		carry.set_physics_process(false)
		carry.cancel_transfers()
		persist_error = "Field progress paused. Save error %d." % result
		_refresh_field()
	else:
		last_good = outcome.state


class SaveScheduler extends RefCounted:
	const MIN_INTERVAL_MSEC := 750

	var store
	var dirty := false
	var task_id := -1
	var last_start_msec := -1000000
	var commits_started := 0
	var requests := 0
	var clock := Callable()
	var _costs := {}
	var _state := {}
	var _worker_result := OK
	var _worker_thread := -1

	func configure(save_store, now: Callable = Callable()) -> void:
		store = save_store
		clock = now

	func _now() -> int:
		return int(clock.call()) if clock.is_valid() else Time.get_ticks_msec()

	func request() -> void:
		dirty = true
		requests += 1

	## Warden issue 6 (0.10.8): while a transfer is in flight its pieces are
	## only counted in memory; the profile is written once when the transfer
	## ends. A transfer longer than MAX_HOLD_MSEC still saves (crash safety),
	## and pause/close flush() always writes.
	const MAX_HOLD_MSEC := 8000
	var held := false
	var held_since := 0

	func hold(active: bool) -> void:
		if active == held: return
		held = active
		if active:
			held_since = _now()
		elif dirty:
			last_start_msec = -1000000

	func busy() -> bool:
		return task_id >= 0

	## capture() runs on the main thread and returns {"costs":..., "state":...}.
	## Returns {} or {"result": Error, "state": committed snapshot} when a commit
	## finished since the last call.
	func poll(capture: Callable) -> Dictionary:
		var out := {}
		if task_id >= 0 and WorkerThreadPool.is_task_completed(task_id):
			out = _finish()
		var holding := held and _now() - held_since < MAX_HOLD_MSEC
		if dirty and task_id < 0 and not holding and _now() - last_start_msec >= MIN_INTERVAL_MSEC:
			_start(capture.call())
		return out

	## Pause/close path: wait for the running commit, then commit the latest state.
	func flush(capture: Callable) -> Dictionary:
		var out := {}
		if task_id >= 0:
			out = _finish()
		if dirty and (out.is_empty() or out.result == OK):
			_start(capture.call())
			var last := _finish()
			if not last.is_empty(): out = last
		return out

	func _start(captured: Dictionary) -> void:
		dirty = false
		last_start_msec = _now()
		commits_started += 1
		_costs = captured.costs
		_state = captured.state
		task_id = WorkerThreadPool.add_task(_run, false, "Havenline field save")

	func _run() -> void:
		_worker_thread = OS.get_thread_caller_id()
		var copy := Inventory.new()
		if not copy.configure(_costs) or not copy.restore(_state):
			_worker_result = ERR_INVALID_DATA
			return
		_worker_result = store.commit(copy)

	func _finish() -> Dictionary:
		WorkerThreadPool.wait_for_task_completion(task_id)
		task_id = -1
		_costs = {}
		_state = {}
		return {"result": _worker_result, "state": store.committed_state, "thread": _worker_thread}

var now := 0
var count := 0
func capture()->Dictionary: return {"costs":{}, "state":inventory.state.duplicate(true)}
func check(ok: bool, label: String):
	print(("PASS " if ok else "FAIL ") + label)
	if ok: count += 1
func _initialize(): call_deferred("run")
func run():
	for failure_at in [1,2,0]:
		var s := Store.new()
		s.failure_at = failure_at
		var q := SaveScheduler.new()
		q.configure(s,func()->int:return now)
		persist_blocked = false
		last_good = {"paid":35}
		inventory.state = {"paid":36}
		q.request()
		check(q.poll(capture).is_empty(), "first completion has not yet reached host")
		inventory.state = {"paid":37}
		q.request()
		var out := q.flush(capture)
		check(out.result == (OK if failure_at==0 else ERR_CANT_CREATE), "flush reports last attempted write")
		var durable: int = {1:35,2:36,0:37}[failure_at]
		check(out.state.paid==durable, "result carries last committed snapshot")
		_save_outcome(out)
		check(s.calls == (1 if failure_at==1 else 2), "no subsequent write after failure during flush")
		check(s.committed_state.paid==durable,"durable payment matches last successful write")
		check(inventory.state.paid==durable,"live rollback matches acknowledged disk state")
		check(persist_blocked==(failure_at!=0),"both refusal paths pause the field")
	print("RESULT ",count,"/21")
	quit(0 if count==21 else 1)
