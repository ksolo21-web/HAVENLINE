extends SceneTree
const Session = preload("res://tests/lifecycle_test_profile.gd")
const PROFILE="res://tests/fixtures/camp_hud_paid.json"
var world
var series: Dictionary = {}
var failures: Array = []
func _initialize() -> void:
	call_deferred("run")
func record(key:String, started:int) -> void:
	if not series.has(key):series[key]=[]
	series[key].append(Time.get_ticks_usec()-started)
func check(ok:bool, what:String) -> void:
	if not ok: failures.append(what)
func native_rss_kib() -> int:
	for line in FileAccess.get_file_as_string("/proc/self/status").split("\n"):
		if line.begins_with("VmHWM:"):
			return int(line.trim_prefix("VmHWM:").strip_edges().get_slice(" ",0))
	return -1
func run() -> void:
	world=load("res://field_opening.tscn").instantiate()
	root.add_child(world)
	current_scene=world
	for i in 75:
		await physics_frame
	var layout=world.camp_layout
	var belts=world.settlement_loop.conveyors
	var origin:Vector2=layout.center("saw_bench")
	var dest=Vector2(-7.75,-7.25)
	check(not world.persist_blocked,"Save is writable")
	check(belts.network.routes.size()==8,"Start with all eight paid routes")
	for i in 36:
		var next:Vector2=dest if i%2==0 else origin
		var t:=Time.get_ticks_usec()
		var obstruction:String=layout.reason("saw_bench",next)
		record("placement_validation_us",t)
		check(obstruction.is_empty(),"Proposed location failed validation")
		t=Time.get_ticks_usec()
		var accepted:bool=layout.relocate("saw_bench",next)
		record("relocation_and_persistence_us",t)
		check(accepted,"Move did not commit")
		t=Time.get_ticks_usec()
		belts.refresh_paths()
		record("synchronous_conveyor_rebuild_us",t)
		check(belts.network.routes.size()==8,"Conveyor route count changed")
		if belts.network.routes.size()==8:
			check(belts.network.routes.wood[-1].is_equal_approx(world.processors.input_position("wood")),"Moved saw endpoint mismatch")
		for j in 12:
			t=Time.get_ticks_usec()
			belts.refresh_paths()
			record("unchanged_refresh_us",t)
		await process_frame
		await process_frame
	check(layout.center("saw_bench").is_equal_approx(layout._snap("saw_bench",origin)),"Did not restore original site")
	var old:=Time.get_ticks_usec()
	for i in 180:
		await physics_frame
		record("headless_physics_interval_us",old)
		old=Time.get_ticks_usec()
	var report={"engine":Engine.get_version_info().string,"display_server":DisplayServer.get_name(),"physics_hz":Engine.physics_ticks_per_second,"candidate":"ef00557e56fc81e79875dd0ba65635a1079d5ca8","fixture":PROFILE,"raw_us":series,"failures":failures,"peak_process_rss_kib":native_rss_kib(),"godot_static_memory_peak_bytes":int(Performance.get_monitor(Performance.MEMORY_STATIC_MAX)),"routes_end":belts.network.routes.size()}
	var json=FileAccess.open("/tmp/t11-perf-agent-raw.json",FileAccess.WRITE)
	json.store_string(JSON.stringify(report))
	json.close()
	world.set_physics_process(false)
	await Session.drain_field_audio(self,world)
	world.queue_free()
	await process_frame
	quit(int(not failures.is_empty()))
