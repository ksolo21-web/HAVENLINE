extends SceneTree
const Inventory = preload("res://field_inventory.gd")
const Save = preload("res://field_save.gd")
class FaultSave extends Save:
	var writes := 0
	var fail_write := 0
	func _write_locked(i: Inventory) -> Error:
		writes += 1
		if writes == fail_write: return ERR_CANT_CREATE
		return super._write_locked(i)
var tick := 0
var inv := Inventory.new()
func _initialize(): call_deferred("run")
func capture() -> Dictionary: return {"costs":{}, "state":inv.snapshot()}
func set_paid(value:int) -> void:
	inv.restore({"paid":value, "collected":{}, "version":18})
func run():
	var a := OS.get_cmdline_user_args()
	var store := FaultSave.new()
	if not store.configure(PackedStringArray()): quit(3); return
	if a[0] == "cold":
		var err := store.load_into(inv)
		print("COLD status=",err," paid=",inv.state.get("paid",-1))
		quit(0 if err == OK and int(inv.state.paid) == int(a[1]) else 4)
		return
	set_paid(35)
	if store.commit(inv) != OK: quit(5); return
	var last_good := inv.snapshot()
	var q := Save.SaveScheduler.new()
	q.configure(store,func() -> int: return tick)
	var flush := a[0] == "flush"
	store.fail_write = 3 if flush else 2
	set_paid(36 if flush else 35)
	q.request()
	q.poll(capture)
	if q.task_id < 0: quit(6); return
	for i in 1000:
		if WorkerThreadPool.is_task_completed(q.task_id): break
		OS.delay_msec(1)
	if not WorkerThreadPool.is_task_completed(q.task_id): quit(7); return
	set_paid(37 if flush else 36)
	q.request()
	tick = 1000
	var result := q.flush(capture) if flush else q.poll(capture)
	if result.get("result") != ERR_CANT_CREATE: quit(8); return
	var fix := a[1] == "fix"
	inv.restore(result.state if fix and not result.state.is_empty() else last_good)
	var had_queued := q.busy()
	if had_queued: q.flush(capture)
	print("HOST paid=",inv.state.paid," store=",store.committed_state.paid," queued=",had_queued," writes=",store.writes)
	var expected_host := 36 if flush and fix else 35
	var expected_disk := 35 if not flush and fix else 36
	quit(0 if int(inv.state.paid) == expected_host and int(store.committed_state.paid) == expected_disk and had_queued == (not flush and not fix) else 9)
