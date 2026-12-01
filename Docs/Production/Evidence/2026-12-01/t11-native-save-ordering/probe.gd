extends "res://tests/qa_t11_basic_placement.gd"

# Deterministic injection: the chosen commit encounters a real competing lock
# inside the disposable profile. The other commit uses the unmodified journal.
class ControlledStore extends RefCounted:
	var backend
	var fail_number:int
	var attempts:Array=[]
	var lock_valid:=false
	var committed_state:Dictionary:
		get:return backend.committed_state
	func commit(inv) -> Error:
		var n:=attempts.size()+1
		var lock:String=backend.directory.path_join(backend.LOCK)
		var marker_path:=lock.path_join("owner-%d"%OS.get_process_id())
		if n==fail_number:
			var mk:=DirAccess.make_dir_absolute(lock)
			var marker:=FileAccess.open(marker_path,FileAccess.WRITE) if mk==OK else null
			if marker==null:return ERR_CANT_CREATE
			marker.close()
			lock_valid=true
		var code:Error=backend.commit(inv)
		if n==fail_number:
			DirAccess.remove_absolute(marker_path)
			DirAccess.remove_absolute(lock)
		attempts.append({"n":n,"wood":int(inv.stored.wood),"result":code})
		return code

func wait_worker(scheduler) -> bool:
	for i in 500:
		if not scheduler.busy():return false
		if WorkerThreadPool.is_task_completed(scheduler.task_id):return true
		OS.delay_msec(2)
	return false

func writer(profile:String) -> void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood"]:open_site(id)
	field._persist_world()
	field.flush_saves()
	var before:int=field.last_good.stored.wood
	verify("stable native baseline has zero deposited fixture wood",not field.persist_blocked and before==0)
	var pause:bool="--poll" not in OS.get_cmdline_user_args()
	var store:=ControlledStore.new()
	store.backend=field.field_save
	store.fail_number=2 if pause else 1
	var scheduler=field.save_scheduler
	scheduler.configure(store)
	scheduler.last_start_msec=-1000000
	verify("A is a valid native one-wood deposit",field.inventory.collect("qa-order-A","wood") and field.inventory.deposit("wood",1))
	scheduler.request()
	field._service_saves()
	verify("A is queued without adopting result",scheduler.busy() and field.last_good.stored.wood==0)
	verify("B is a valid newer deposit, in memory only",field.inventory.collect("qa-order-B","wood") and field.inventory.deposit("wood",1))
	scheduler.request()
	verify("controlled native worker A reaches a result",wait_worker(scheduler))
	var next_queued:=false
	if pause:
		field.set_physics_process(true)
		field.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
		field.set_physics_process(false)
	else:
		scheduler.last_start_msec=-1000000
		field._service_saves()
		next_queued=scheduler.busy()
		verify("first rejection puts the field into save error and rolls back inventory",field.persist_blocked and field.inventory.stored.wood==0)
		if next_queued:
			verify("successor finishes natively",wait_worker(scheduler))
			field._service_saves()
	verify("selected native store call encountered a real lock",store.lock_valid and store.attempts.size()>=1 and store.attempts[store.fail_number-1].result==ERR_BUSY)
	if pause:
		verify("pause writes A and rejects B, never writing its two-wood inventory",store.attempts.size()==2 and store.attempts[0].result==OK and store.attempts[0].wood==1 and store.attempts[1].wood==2)
	report={"pause":pause,"attempts":store.attempts.duplicate(true),"next_queued":next_queued,"error":field.persist_blocked,"live_wood":field.inventory.stored.wood,"last_good_wood":field.last_good.stored.wood,"durable_wood":store.committed_state.stored.wood,"writer":OS.get_process_id()}
	var f:=FileAccess.open(profile.path_join("ordering.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(report))
	f.close()

func placement_cold(profile:String) -> void:
	report=JSON.parse_string(FileAccess.get_file_as_string(profile.path_join("ordering.json")))
	report["cold_wood"]=field.inventory.stored.wood
	report["cold_a"]=field.inventory.collected.has("qa-order-A")
	report["cold_b"]=field.inventory.collected.has("qa-order-B")
	verify("separate native process reopens last committed snapshot",not field.persist_blocked and int(report.writer)!=OS.get_process_id() and report.cold_wood==int(report.durable_wood))
	verify("reopened cargo tokens correspond exactly to committed fixture stock",report.cold_a==(report.cold_wood>=1) and report.cold_b==(report.cold_wood>=2))
