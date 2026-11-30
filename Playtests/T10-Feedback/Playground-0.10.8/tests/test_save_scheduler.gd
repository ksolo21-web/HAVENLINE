extends SceneTree
## 0.10.8 regression: coalesced, off-main-thread field saves.
## Run: godot --headless --path <run tree> --script res://forge_tests/test_save_scheduler.gd
const Scheduler = preload("res://field_save.gd").SaveScheduler
const Store = preload("res://field_save.gd")
const Inventory = preload("res://field_inventory.gd")
const Progress = preload("res://field_progression.gd")
var failures: Array[String] = []
var fake_now := 0

class FakeStore:
	var committed_state := {}
	var calls := 0
	var threads: Array[int] = []
	func commit(inv) -> int:
		calls += 1
		threads.append(OS.get_thread_caller_id())
		committed_state = inv.snapshot()
		return OK

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failures.append(label)

func ledger() -> Inventory:
	var inv := Inventory.new()
	inv.configure(Progress.offers())
	return inv

func capture_of(inv: Inventory) -> Callable:
	return func(): return {"costs": inv.configured_costs.duplicate(true), "state": inv.snapshot().duplicate(true)}

func _initialize() -> void:
	var main := OS.get_main_thread_id()
	# 1. Thirty events per second (hopper cadence) produce at most 2 commits/s.
	var inv := ledger()
	var store := FakeStore.new()
	var s := Scheduler.new()
	s.configure(store, func(): return fake_now)
	var finished := 0
	for step in 31:
		fake_now = step * 33
		inv.collect("wood-%d" % step, "wood")
		s.request()
		if not s.poll(capture_of(inv)).is_empty(): finished += 1
		OS.delay_msec(2)
	s.flush(capture_of(inv))
	check(s.requests == 31, "31 gameplay events requested a save")
	check(s.commits_started <= 3, "31 events in 1 s started <= 3 commits (got %d)" % s.commits_started)
	check(store.calls == s.commits_started, "every started commit ran exactly once")
	check(store.threads.all(func(t): return t != main), "commits ran off the main thread")
	check(store.committed_state.collected.size() == 31, "final flush persisted the newest state")
	# 2. Pause/close flush commits immediately, even inside the interval.
	var before := store.calls
	inv.collect("wood-late", "wood")
	s.request()
	s.flush(capture_of(inv))
	check(store.calls == before + 1, "pause/close flush commits immediately")
	check(not s.busy() and not s.dirty, "flush leaves nothing pending")
	# 3. No request -> no commit.
	before = store.calls
	fake_now += 5000
	s.poll(capture_of(inv))
	check(store.calls == before, "idle frames never commit")
	# 4. Real field_save.gd store in a disposable profile: data survives reload.
	var dir := "/tmp/havenline-l1-v3-forge%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(dir.path_join("L1-DISPOSABLE"), FileAccess.WRITE)
	f.store_string("HAVENLINE-ALFRED-V3-DISPOSABLE\n")
	f.close()
	var real := Store.new()
	var args := PackedStringArray(["--l1-disposable-profile=" + dir])
	check(real.configure(args), "disposable profile configured")
	var live := ledger()
	real.load_into(live)
	var rs := Scheduler.new()
	rs.configure(real)
	var main_us: Array[int] = []
	for i in 120:
		live.collect("stone-%d" % i, "stone")
		var t0 := Time.get_ticks_usec()
		rs.request()
		rs.poll(capture_of(live))
		main_us.append(Time.get_ticks_usec() - t0)
		OS.delay_msec(8)
	var outcome := rs.flush(capture_of(live))
	check(outcome.get("result", -1) == OK, "real store commit OK")
	var reread := ledger()
	var again := Store.new()
	again.configure(args)
	check(again.load_into(reread) == OK and reread.collected.size() == 120, "real store reload has all 120 receipts")
	# Before/after main-thread cost on this box (not a phone).
	var sync_us: Array[int] = []
	var sync_store := Store.new()
	sync_store.configure(args)
	var sync_inv := ledger()
	sync_store.load_into(sync_inv)
	for i in 120:
		sync_inv.collect("meat-%d" % i, "meat")
		var t0 := Time.get_ticks_usec()
		sync_store.commit(sync_inv)
		sync_us.append(Time.get_ticks_usec() - t0)
	print("BENCH_SAVE_MAIN_THREAD_US before(sync per event) avg=%.0f p95=%d worst=%d commits=120 | after(scheduler) avg=%.0f p95=%d worst=%d commits=%d" % [_avg(sync_us), _p95(sync_us), sync_us.max(), _avg(main_us), _p95(main_us), main_us.max(), rs.commits_started])
	for name in DirAccess.get_files_at(dir): DirAccess.remove_absolute(dir.path_join(name))
	DirAccess.remove_absolute(dir)
	print("SAVE_SCHEDULER ", "OK" if failures.is_empty() else "FAILED %s" % [failures])
	quit(0 if failures.is_empty() else 1)

func _avg(a: Array[int]) -> float:
	var t := 0
	for v in a: t += v
	return float(t) / maxi(1, a.size())

func _p95(a: Array[int]) -> int:
	var b := a.duplicate()
	b.sort()
	return b[mini(b.size() - 1, int(b.size() * 0.95))]
