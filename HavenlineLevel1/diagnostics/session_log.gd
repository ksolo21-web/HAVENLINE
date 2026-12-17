extends Logger
## Engine callbacks may run on arbitrary threads. No I/O, stack frames,
## descriptions, console text or arbitrary strings cross this boundary.
const LIMIT := 24
const STALL_MS := 3000
const HITCH_MS := 100
const MAX_BYTES := 8192
const EVENTS := ["start","field","level","menu","purchase","raid started","raid ended","save","pause","resume","level complete","stall","save failed","closed"]
const KINDS := ["engine","warning","script","shader"]
const SOURCES := ["engine","field_opening.gd","field_save.gd","field_inventory.gd","field_camp_dock.gd","field_raid_wave.gd","field_enemy.gd","field_owl.gd","field_settlement_loop.gd","field_hud.gd","field_level_complete.gd"]
var mutex := Mutex.new()
var session := {"events":[],"errors":[],"stalls":[],"hitches":0}
var previous := {}
var interrupted := false
var folder := ""
var dirty := false
var stopping := false
var active := true
var stalled := false
var heartbeat := 0
var started := 0
var worker := Thread.new()
var marker := "running"
var file := "current.json"

func _log_error(_fn:String, path:String, line:int, _code:String, _detail:String, _notify:bool, kind:int, _trace:Array[ScriptBacktrace]) -> void:
	var source := maxi(0,SOURCES.find(path.get_file()))
	mutex.lock()
	var errors: Array = session.errors
	var row := [clampi(kind,0,3),source,clampi(line,0,999999)]
	if errors.is_empty() or errors.back().slice(0,3)!=row:
		errors.append(row+[1])
		if errors.size()>LIMIT: errors.pop_front()
	else:
		errors.back()[3] = mini(99999,errors.back()[3]+1)
	dirty = true
	mutex.unlock()

func _publish(name:String, text:String) -> bool:
	if text.to_utf8_buffer().size()>MAX_BYTES: return false
	var stage := folder.path_join("pending")
	var handle := FileAccess.open(stage,FileAccess.WRITE)
	if not handle: return false
	handle.store_string(text)
	handle.flush()
	var ok := handle.get_error()==OK
	handle.close()
	return ok and DirAccess.rename_absolute(stage,folder.path_join(name))==OK

func _read(name:String) -> Dictionary:
	var path := folder.path_join(name)
	if not FileAccess.file_exists(path): return {}
	var handle := FileAccess.open(path,FileAccess.READ)
	if not handle or handle.get_length()>MAX_BYTES: return {}
	var json := JSON.new()
	if json.parse(handle.get_as_text())!=OK or not json.data is Dictionary: return {}
	var record: Dictionary = json.data
	if not record.get("hitches") is float: return {}
	for key in ["errors","events","stalls"]:
		if not record.get(key) is Array or record[key].size()>LIMIT: return {}
		for row in record[key]:
			if not row is Array or row.size()!=(4 if key=="errors" else 3): return {}
			for n in row:
				if not n is float or not is_finite(n) or n<0 or n>999999: return {}
	return record

func begin(path:String, threaded := true) -> bool:
	folder = path
	if DirAccess.make_dir_recursive_absolute(path)!=OK: return false
	interrupted = FileAccess.file_exists(path.path_join(marker))
	var prior := _read(file)
	if interrupted and not prior.is_empty():
		if not _publish("previous.json",JSON.stringify(prior)): return false
	previous = prior if interrupted else _read("previous.json")
	started = Time.get_ticks_msec()
	heartbeat = started
	event("start")
	if not _publish(marker,"running") or not _publish(file,JSON.stringify(session)): return false
	return not threaded or worker.start(_watch)==OK

func _append(name:String, value:int, now:int) -> void:
	var events: Array = session.events
	events.append([mini(999999,maxi(0,now-started)/1000),EVENTS.find(name),clampi(value,0,999)])
	if events.size()>LIMIT: events.pop_front()
	dirty = true

func event(name:String, value := 0) -> void:
	if name not in EVENTS: return
	mutex.lock()
	_append(name,value,Time.get_ticks_msec())
	mutex.unlock()

func foreground(on:bool) -> void:
	mutex.lock()
	if active!=on:
		active = on
		stalled = false
		heartbeat = Time.get_ticks_msec()
		_append("resume" if on else "pause",0,heartbeat)
	mutex.unlock()

func _detect(now:int) -> void:
	if active and not stalled and now-heartbeat>=STALL_MS:
		stalled = true
		_append("stall",(now-heartbeat)/1000,now)
		session.stalls = session.events.duplicate(true)

func beat(now:int) -> void:
	mutex.lock()
	_detect(now)
	if active and now-heartbeat>=HITCH_MS:
		session.hitches = mini(999999,session.hitches+1)
		dirty = true
	heartbeat = now
	stalled = false
	mutex.unlock()

func flush(now:int) -> void:
	mutex.lock()
	_detect(now)
	var snapshot := session.duplicate(true) if dirty else {}
	dirty = false
	mutex.unlock()
	if not snapshot.is_empty() and not _publish(file,JSON.stringify(snapshot)):
		mutex.lock()
		dirty = true
		mutex.unlock()

func _watch() -> void:
	while true:
		OS.delay_msec(100)
		mutex.lock()
		var done := stopping
		mutex.unlock()
		if done: return
		flush(Time.get_ticks_msec())

func close() -> void:
	mutex.lock()
	stopping = true
	mutex.unlock()
	if worker.is_started(): worker.wait_to_finish()
	event("closed")
	flush(Time.get_ticks_msec())
	DirAccess.remove_absolute(folder.path_join(marker))

func snapshot() -> Dictionary:
	mutex.lock()
	var state := session.duplicate(true)
	mutex.unlock()
	return state

func _events(rows:Array) -> String:
	var parts := PackedStringArray()
	for row in rows:
		if int(row[1])>=EVENTS.size(): continue
		var label: String = EVENTS[int(row[1])]
		parts.append("%ds %s%s"%[row[0],label," %d"%row[2] if row[2] else ""])
	return " / ".join(parts)

func describe(record:Dictionary) -> String:
	if record.is_empty(): return "No history"
	var lines := PackedStringArray(["Hitches ≥100 ms: %d"%clampi(int(record.hitches),0,999999),"Events: "+_events(record.events)])
	if not record.stalls.is_empty(): lines.append("Stall ≥3 s: "+_events(record.stalls))
	for problem in record.errors:
		if problem[0]<KINDS.size() and problem[1]<SOURCES.size():
			lines.append("%s · %s line %d ×%d"%[KINDS[int(problem[0])],SOURCES[int(problem[1])],problem[2],problem[3]])
	return "\n".join(lines)
