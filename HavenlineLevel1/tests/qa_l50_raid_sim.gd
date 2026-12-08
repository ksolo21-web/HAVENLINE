extends SceneTree

const Checks = preload("support/raid_sim/policy_checks.gd")
const Report = preload("support/raid_sim/report.gd")
const Drift = preload("support/raid_sim/drift.gd")
const Historical = preload("harness/l50_raid_sim_sweep.gd")
const KNOWN_MISMATCH := "L50 archived combat or geometry calibration mismatch"

func _initialize() -> void:
	var failures: Array = []
	var checks := Checks.new().run()
	for key: String in checks:
		if not checks[key]: failures.append(key)
	if checks.size()!=19 or not failures.is_empty():
		print("L50_POLICY ",JSON.stringify({"failures":failures,"count":checks.size()}))
		quit(1)
		return

	var report := Report.new()
	var geometry := report.geometry_check()
	var calibration := report.calibration()
	var recorded: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Report.FIX+"calibration.json"))
	var results: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Report.FIX+"results.json"))
	var first := Report.with_status(calibration.status,{"rows":report.reduced()})
	var second := Report.with_status(calibration.status,{"rows":Report.new().reduced()})
	if first != second: failures.append("deterministic JSON differs across fresh simulations")
	if not flight_probe(report): failures.append("help bolt did not resolve against its original target after turn-back")
	if results.get("schema") != Report.SCHEMA or results.get("input_hashes")!=report.hashes:
		failures.append("results schema or source hashes differ")
	if results.get("status") != calibration.status or recorded.get("hashes") != report.hashes:
		failures.append("recorded verdict or calibration fixtures differ")
	if recorded.calibration != JSON.parse_string(JSON.stringify(calibration, "", true, true)):
		failures.append("live Tier A or Tier B observations differ from the recorded calibration")
	if recorded.geometry != JSON.parse_string(JSON.stringify(geometry, "", true, true)):
		failures.append("live geometry observations differ from the recorded geometry receipt")
	var forbidden := RegEx.create_from_string("\\b(?:defense\\.tower_"+"e|tower_"+"se_standalone|tower_"+"core_standalone)\\b")
	for name: String in Report.INPUTS+["calibration","results"]:
		if forbidden.search(FileAccess.get_file_as_string(Report.FIX+name+".json")) != null: failures.append("obsolete identifier in "+name)
	if forbidden.search(first) != null: failures.append("obsolete identifier in reduced output")
	print("L50_DRIFT ",JSON.stringify(Drift.run(report.data.geometry_east_L50)))
	print("L50_POLICY ",JSON.stringify({"count":checks.size(),"geometry":geometry.measured,"status":calibration.status}))
	if not failures.is_empty():
		print("L50_CHECKS ",JSON.stringify({"failures":failures}))
		quit(1)
		return
	if calibration.status=="UNCALIBRATED" or not Historical.geometry_passes(geometry):
		print("ERROR: "+KNOWN_MISMATCH)
		quit(1)
		return
	quit()

func flight_probe(report: Report) -> bool:
	var sim := report.sim
	var policy = preload("support/raid_sim/policy.gd")
	sim.run(report.data.orders.native.N02,{"help":true,"los":"assumed_clear","timing":"flight","contact":.075})
	sim.clocks.assign([policy.new(1000),policy.new(1000),policy.new(1000)])
	sim.events.clear()
	sim.credited.clear()
	sim.flights.clear()
	sim.retain_events = true
	sim.enemies.clear()
	sim.first_live = [-1,0,-1]
	sim.eligible_at = [-1,-1,-1]
	var east := preload("support/raid_sim/engine.gd").Raider.new()
	east.id = 1
	east.side = 1
	east.health = 44
	east.position = sim.gates[1]+Vector3.UP
	var south := preload("support/raid_sim/engine.gd").Raider.new()
	south.id = 2
	south.side = 0
	south.health = 44
	south.position = sim.gates[0]+Vector3.UP
	for tick in range(61):
		sim.advance_flights(tick,false)
		sim.fire(tick,[[] if tick<=20 else [south],[east],[]],false)
		sim.advance_flights(tick,true)
	var help_id := "tower_se_south/1"
	var impacts := sim.events.filter(func(e): return e.event=="bolt_impact" and e.bolt_id==help_id)
	var own := sim.events.filter(func(e): return e.event=="shot_fired" and e.clock_id=="tower_se_south" and e.mode=="own")
	return impacts.size()==1 and impacts[0].gate=="east" and impacts[0].tick>21 \
		and not own.is_empty() and own[0].tick==40 and own[0].target_gate=="south"
