extends RefCounted
## QA proof: one cold import-cache PackedScene request, with the authored stage
## still visible until the exact final is loaded and instantiated off-tree.
var state: String = "idle"
var anchor:Node3D
var interim:Node3D
var final:Node3D
var path:String
var request_count:=0
var commits:=0
var receipt_accepted:=false
var abandoned:=false
var status_seen:Array[int]=[]
var pack_weak:WeakRef
var timers:Dictionary={}

func configure(node:Node3D, phase:Node3D)->void:
	anchor=node
	interim=phase
	anchor.add_child(interim)
	interim.hide()

func request(candidate:String)->bool:
	if state!="idle" or final!=null:return false
	path=candidate
	var started:=Time.get_ticks_usec()
	var result:=ResourceLoader.load_threaded_request(path,"PackedScene",false,ResourceLoader.CACHE_MODE_IGNORE_DEEP)
	timers["request_usec"]=Time.get_ticks_usec()-started
	request_count+=1
	state="loading" if result==OK else "failed"
	return result==OK

func confirm(id:int)->bool:
	var started:=Time.get_ticks_usec()
	if id!=1 or receipt_accepted or abandoned:return false
	receipt_accepted=true
	interim.show()
	timers["confirm_usec"]=Time.get_ticks_usec()-started
	return true

func withdraw()->bool:
	if receipt_accepted or state=="confirmed":return false
	abandoned=true
	return true

func poll(may_swap:bool)->void:
	if state!="loading":return
	var observed:=ResourceLoader.load_threaded_get_status(path)
	if status_seen.is_empty() or observed!=status_seen.back():status_seen.append(observed)
	match observed:
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		ResourceLoader.THREAD_LOAD_LOADED:
			if (not receipt_accepted or not may_swap) and not abandoned:return
			# Never call blocking getter until LOADED. Deferred until the handoff
			# so the slot pins only the background load, not a second scene.
			var started:=Time.get_ticks_usec()
			var loaded:=ResourceLoader.load_threaded_get(path) as PackedScene
			timers["get_ready_usec"]=Time.get_ticks_usec()-started
			if loaded==null:state="failed";return
			pack_weak=weakref(loaded)
			if abandoned:state="cancelled";return
			started=Time.get_ticks_usec()
			var instance:=loaded.instantiate() as Node3D
			timers["instantiate_usec"]=Time.get_ticks_usec()-started
			if instance==null:state="failed";return
			started=Time.get_ticks_usec()
			instance.hide()
			anchor.add_child(instance)
			instance.show()
			final=instance
			commits+=1
			# Single event-loop turn; there is no yield between show and retire.
			interim.hide()
			interim.free()
			interim=null
			timers["attach_and_swap_usec"]=Time.get_ticks_usec()-started
			state="confirmed"
		ResourceLoader.THREAD_LOAD_FAILED:
			var bad:=ResourceLoader.load_threaded_get(path)
			assert(bad==null)
			state="cancelled" if abandoned else "failed"
		ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			state="cancelled" if abandoned else "failed"
