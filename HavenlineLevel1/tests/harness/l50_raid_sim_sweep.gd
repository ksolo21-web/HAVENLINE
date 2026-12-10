extends SceneTree

const Report = preload("../support/raid_sim/report.gd")
const Markdown = preload("../support/raid_sim/markdown.gd")
const Checks = preload("../support/raid_sim/policy_checks.gd")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out_at := args.find("--out")
	if out_at < 0 or out_at+1 >= args.size():
		printerr("Specify --out <dir>")
		quit(2)
		return
	var checks := Checks.new().run()
	if checks.size()!=19 or checks.values().has(false):
		printerr("Policy checks failed")
		quit(1)
		return
	var path := args[out_at+1]
	if DirAccess.make_dir_recursive_absolute(path) != OK:
		printerr("Could not create result directory")
		quit(2)
		return
	var report := Report.new()
	if "--summaries-only" in args:
		var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path.path_join("results.json")))
		write_summaries(path,saved.status,saved)
		quit()
		return
	if "--calibration-only" in args:
		var calibration := report.calibration()
		var geometry := report.geometry_check()
		var archive := {"status":calibration.status,"calibration":calibration,"geometry":geometry,"hashes":report.hashes}
		write(path,"calibration.json",Report.with_status(calibration.status,{"calibration":calibration,"geometry":geometry,"hashes":report.hashes}))
		write(path,"calibration_report.md",Markdown.calibration(archive))
		print("L50_CALIBRATION ", JSON.stringify(calibration.tier_a))
		quit(int(calibration.status=="UNCALIBRATED" or not geometry_passes(geometry)))
		return
	var measured_path := path.path_join("calibration.json")
	if not FileAccess.file_exists(measured_path):
		printerr("Run --calibration-only before the sweep")
		quit(2)
		return
	var evidence: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(measured_path))
	if evidence.hashes!=report.hashes:
		printerr("Calibration was recorded from different fixtures")
		quit(2)
		return
	var draw_at := args.find("--trace")
	if draw_at >= 0:
		if draw_at+1 >= args.size():
			printerr("Specify a ticket ID after --trace")
			quit(2)
			return
		var ticket := args[draw_at+1]
		var panel := "native" if report.data.orders.native.has(ticket) else "chains"
		if not report.data.orders[panel].has(ticket):
			printerr("Unknown ticket")
			quit(2)
			return
		var config := {"contact":report.data.combat.poor,"timing":"flight","help":true,"los":"assumed_clear"}
		var waves: Array = report.data.orders[panel][ticket]
		var on := report.sim.run(waves,config,-1,true)
		config.help = false
		var off := report.sim.run(waves,config,-1,true)
		for run: Dictionary in [on,off]: run.south_trace = Array(run.south_trace)
		write(path,"trace_"+ticket+".json",Report.with_status(evidence.status,{
			"on":on,"off":off,"flight_calibrated":false,
		}))
		quit()
		return
	var screen := report.variant_grid()
	var payload := report.full(screen)
	payload.merge({"schema":Report.SCHEMA,"input_hashes":report.hashes,"calibration":evidence.calibration,
		"geometry":evidence.geometry,"arm_screen":screen,"flight_calibrated":false,"missing_inputs":report.data.assumptions.inputs.keys()})
	write(path,"results.json",Report.with_status(evidence.status,payload))
	write_summaries(path,evidence.status,payload)
	print("L50_SWEEP ",JSON.stringify({"expected_runs":payload.rows.size(),"seeded_runs":payload.seeded.size(),"geometry_survivors":screen.survivors.size()}))
	quit()

static func geometry_passes(geometry: Dictionary) -> bool:
	for checks: Array in geometry.comparisons:
		for row: Dictionary in checks:
			if row.expected==null or row.field=="/pitch_deg": continue
			if not (row.match or row.close): return false
	return true

func write(dir: String, name: String, body: String) -> void:
	var handle := FileAccess.open(dir.path_join(name),FileAccess.WRITE)
	assert(handle != null)
	handle.store_string(body)

func write_summaries(path: String, status: String, payload: Dictionary) -> void:
	var grouped := {}
	for row: Dictionary in payload.rows:
		if not grouped.has(row.variant): grouped[row.variant] = []
		grouped[row.variant].append(row)
	for variant: String in grouped:
		write(path,"summary_"+variant+".md",Markdown.summary(status,variant,grouped[variant],payload.arm_screen))
	write(path,"calibration_report.md",Markdown.calibration({
		"status":status,"calibration":payload.calibration
	}))
