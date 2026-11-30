extends RefCounted
## Coalesced, off-main-thread field saves (0.10.8).
##
## Gameplay only marks the profile dirty. At most one commit starts per
## MIN_INTERVAL_MSEC and it runs as a WorkerThreadPool task, so the existing
## checksum compare, staged write, read-back verification and atomic rename in
## field_save.gd never block a rendered frame. Pause and close call flush(),
## which finishes any running task and then commits the newest state before
## the app is suspended or quits.
const Inventory = preload("res://field_inventory.gd")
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

func busy() -> bool:
	return task_id >= 0

## capture() runs on the main thread and returns {"costs":..., "state":...}.
## Returns {} or {"result": Error, "state": committed snapshot} when a commit
## finished since the last call.
func poll(capture: Callable) -> Dictionary:
	var out := {}
	if task_id >= 0 and WorkerThreadPool.is_task_completed(task_id):
		out = _finish()
	if dirty and task_id < 0 and _now() - last_start_msec >= MIN_INTERVAL_MSEC:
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
