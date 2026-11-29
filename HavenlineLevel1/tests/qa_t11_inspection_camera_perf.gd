extends "res://tests/qa_t11_live_shelter_inspection.gd"

const Probe=preload("res://tests/t11_inspection_perf_probe.gd")
var samples:Dictionary={}

func _initialize() -> void:
	for name:String in ["solve_us","active_us","ordinary_us","mesh_build_us","mesh_cached_us","attach_us"]:
		var values:Array[int]=[]
		samples[name]=values
	super()

func inspection_instance():
	var observer:=Probe.new()
	observer.samples=samples
	observer.prewarm="--t11-perf-prewarm" in OS.get_cmdline_user_args()
	return observer

func summary(values:Array[int])->Dictionary:
	if values.is_empty():return {"count":0}
	var rows:=values.duplicate()
	rows.sort()
	var n:=rows.size()
	return {"count":n,"p50_us":rows[ceili(n*.50)-1],"p95_us":rows[ceili(n*.95)-1],"p99_us":rows[ceili(n*.99)-1],"max_us":rows[-1],"first_us":values[0]}

func extra_projection_trials(mesh:MeshInstance3D)->void:
	await super(mesh)
	print("T11_CAMERA_CPU "+JSON.stringify({
		"scope":"headless Linux engine function wall-time, including timer and sampler overhead; not a mobile frame metric",
		"cases":results.keys(),
		"prewarm":"--t11-perf-prewarm" in OS.get_cmdline_user_args(),
		"attach":summary(samples.attach_us),
		"strict_solver":summary(samples.solve_us),
		"active_follow":summary(samples.active_us),
		"ordinary_follow_instrumented":summary(samples.ordinary_us),
		"initial_exact_mesh":summary(samples.mesh_build_us),
		"cached_mesh":summary(samples.mesh_cached_us),
	}))
