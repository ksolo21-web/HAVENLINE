extends SceneTree
const Save = preload("res://field_save.gd")
const Inventory = preload("res://field_inventory.gd")
var passed := 0
var failed := 0
func check(ok: bool,label: String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	if ok: passed += 1
	else: failed += 1
func payload(paid: int) -> Dictionary:
	return {"version":17, "paid":paid, "collected":{}}
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var disk := Save.new()
	var book := Inventory.new()
	if not disk.configure(PackedStringArray()): quit(2); return
	if "cold" in OS.get_cmdline_user_args():
		check(disk.load_into(book)==OK and int(book.state.get("paid",-1))==37,"separate engine reopens the latest real journal")
		print("RESULT ",passed,"/",passed+failed)
		quit(int(failed>0))
		return
	book.restore(payload(35))
	check(disk.commit(book)==OK and not disk.disk_revision_changed(),"initial publication recognized")
	var gap := Semaphore.new()
	disk.publish_probe = func(): 
		gap.post()
		OS.delay_msec(150)
	var q := Save.SaveScheduler.new()
	q.configure(disk)
	q.request()
	q.poll(func(): return {"costs":{}, "state":payload(36)})
	var fired := false
	for i in 2000:
		if gap.try_wait():
			fired=true
			break
		OS.delay_msec(1)
	check(fired,"real worker reached rename-to-checksum gap")
	var before := Time.get_ticks_msec()
	var changed := disk.disk_revision_changed()
	check(not changed and Time.get_ticks_msec()-before>=70,"in-flight own write is not reported as foreign")
	var out := q.flush(func(): return {"costs":{}, "state":payload(36)})
	check(out.result==OK and disk.committed_state.paid==36,"worker persisted exact new state")
	disk.publish_probe=Callable()
	var other := Save.new()
	var other_book := Inventory.new()
	check(other.configure(PackedStringArray()) and other.load_into(other_book)==OK and other_book.state.paid==36,"second writer starts from the committed revision")
	other_book.restore(payload(37))
	check(other.commit(other_book)==OK and disk.disk_revision_changed(),"separate writer is still detected")
	book.restore(payload(39))
	check(disk.commit(book)==ERR_BUSY,"stale original writer cannot overwrite the newer journal")
	print("RESULT ",passed,"/",passed+failed)
	quit(int(failed>0))
