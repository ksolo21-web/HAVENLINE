extends SceneTree
## One cold device-path load. The CI driver creates a fresh engine for each run.
const Art = preload("res://field_art.gd")
const Tracks = preload("res://field_snow_tracks.gd")
const BALLISTA := "res://assets/field_world/camp_ballista.glb"
const LAUNCHER := "res://assets/field_world/tower_launcher.glb"

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if not Art.can_stream_materials() or RenderingServer.get_current_rendering_method() != "gl_compatibility":
		push_error("Track and tower streaming requires a native GL display")
		quit(1)
		return
	var arena := Node3D.new()
	root.add_child(arena)
	var camera := Camera3D.new()
	arena.add_child(camera)
	camera.position = Vector3(0, 2, 3)
	camera.look_at(Vector3.ZERO)
	var tracks := Tracks.new()
	arena.add_child(tracks)
	tracks.configure(func(_position): return true)
	tracks._emit_mark(Vector3.ZERO,0.0,"wolf",false,1.0)
	var warm := Art.Warmup.new()
	arena.add_child(warm)
	warm.set_process(false)
	warm.queue.append(BALLISTA)
	var deadline := Time.get_ticks_msec() + 15000
	while not BALLISTA in warm.warmed and Time.get_ticks_msec() < deadline:
		warm._warm_next(camera)
		await RenderingServer.frame_post_draw
	var valid := BALLISTA in warm.warmed and tracks.total == 1
	# Close with a second material-bearing request outstanding or just completed.
	warm.queue.append(LAUNCHER)
	warm._warm_next(camera)
	valid = valid and (LAUNCHER in warm.pending or LAUNCHER in warm.warmed)
	arena.free()
	await process_frame
	for path in [BALLISTA, LAUNCHER]:
		valid = valid and ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE
	print("STREAM_TRACKS_TOWER ", JSON.stringify({"pass":valid,"renderer":RenderingServer.get_video_adapter_name()}))
	quit(0 if valid else 1)
