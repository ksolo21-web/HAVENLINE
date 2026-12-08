extends RefCounted

const Raid = preload("engine.gd")
const Geometry = preload("geometry.gd")
const FIX := "res://tests/fixtures/l50_raid_sim/"
const INPUTS := ["assumptions","calibration_targets","combat","geometry_bands","geometry_east_L50","orders"]
const SCHEMA := "havenline.l50-raid-sim-results.v1"
const LOS := ["assumed_clear","blocked","geometry"]
const TIMINGS := ["at_shot","flight"]

var data := {}
var hashes := {}
var geo: Geometry
var sim: Raid
var controls := {}

func _init() -> void:
	for input: String in INPUTS:
		var path := FIX+input+".json"
		data[input] = JSON.parse_string(FileAccess.get_file_as_string(path))
		hashes[input] = FileAccess.get_sha256(path)
	geo = Geometry.new(data.geometry_east_L50)
	sim = Raid.new(geo,data.assumptions,data.combat)

static func with_status(status: String, payload: Dictionary) -> String:
	# Keep the top-line verdict while retaining sorted keys and valid JSON.
	return "{\"status\":\"%s\",\n%s\n}\n" % [status,JSON.stringify(payload,"",true,true).trim_prefix("{").trim_suffix("}")]

func geometry_check() -> Dictionary:
	var measurements := geo.screen(data.geometry_bands,Vector3(3.4,5.8,-7))
	var deltas := []
	for i in measurements.size():
		var actual: Dictionary = measurements[i]
		var expected: Array = data.geometry_bands[i]
		deltas.append(compare({
			"in_range":expected[3],"clear":expected[4],"out_of_range":90-int(expected[3]),
			"margin_m":expected[5],"margin_unpadded_m":expected[6],"pitch_deg":expected[7]
		},actual))
	return {"measured":measurements,"comparisons":deltas}

static func compare(expected, observed, prefix := "") -> Array:
	var rows := []
	if expected is Dictionary:
		for key: String in expected:
			var actual = observed.get(key) if observed is Dictionary else null
			rows.append_array(compare(expected[key],actual,prefix+"/"+key))
	elif expected is Array:
		for i in expected.size():
			var actual = observed[i] if observed is Array and i < observed.size() else null
			rows.append_array(compare(expected[i],actual,prefix+"/%d"%i))
	else:
		var numeric: bool = (expected is int or expected is float) and (observed is int or observed is float)
		var delta = observed-expected if numeric else null
		rows.append({"field": prefix, "expected":expected,"got":observed,"delta":delta,
			"match": expected==observed,
			"close": numeric and (absf(delta) <= .005 if "margin" in prefix else absf(delta) <= 50.0 and "time_ms" in prefix)})
	return rows

func calibration() -> Dictionary:
	var fixture: Dictionary = data.calibration_targets
	var top := []
	var details := []
	var hard_ok := true
	var tier_a := true
	for mode: String in ["clear_on","clear_off","blocked_on","priority_clear","priority_blocked"]:
		var options := {"contact":data.combat.poor,"timing":"at_shot","help":mode!="clear_off",
			"los":"blocked" if "blocked" in mode else "assumed_clear","priority":mode.begins_with("priority")}
		var count := 0
		var worst := 108
		var failures := []
		for ticket: String in data.orders.native:
			var result := sim.run(data.orders.native[ticket],options)
			count += int(result.passed)
			worst = mini(worst,result.floor)
			if not result.passed: failures.append(ticket)
			if fixture.native.has(mode):
				for row: Dictionary in compare(fixture.native[mode][ticket],result):
					row.merge({"mode":mode,"ticket":ticket})
					details.append(row)
					if row.field in ["/floor","/passed"] and not row.match: hard_ok = false
		if fixture.headlines.has(mode):
			var expected: Array = fixture.headlines[mode]
			var got := [count,worst,failures]
			var matches: bool = expected==JSON.parse_string(JSON.stringify(got))
			top.append({"case":"native "+mode,"expected":expected,"got":got,"match":matches})
			tier_a = tier_a and matches
		if fixture.canonical.has(mode):
			var expected: Dictionary = fixture.canonical[mode]
			var result := sim.run(data.orders.chains.C01,options)
			result["south_floor"] = result.floors.south
			result["failure_gate"] = result.first_failure.get("gate")
			var fields := ["passed","floor","time_ms","failure_gate"]
			var want := fields.map(func(key):return expected[key])
			var got := fields.map(func(key):return result[key])
			var matches: bool = want==JSON.parse_string(JSON.stringify(got))
			top.append({"case":"C01 "+mode,"expected":want,"got":got,"match":matches})
			tier_a = tier_a and matches
			for row: Dictionary in compare(expected,result):
				row.merge({"mode":mode,"ticket":"C01"})
				details.append(row)
				if (row.field in ["/floor","/passed","/failure_gate","/south_floor"] or "/floors/" in row.field) and not row.match: hard_ok = false
	return {"status":"UNCALIBRATED" if not tier_a else ("CALIBRATED" if hard_ok else "PARTIAL"),
		"tier_a":top,"tier_b":details,"earlier_acquisition":"MISSING semantics; skipped","timing":"at_shot"}

func variant_grid() -> Dictionary:
	var arms := []
	var survivors := []
	for bearing: int in [0,-20,20]:
		for percent: int in [100,85,70,55,40]:
			for height: float in [5.8,4.6,3.8]:
				var plan := Vector2(3.4,-7).rotated(deg_to_rad(bearing))*percent/100.0
				var offset := Vector3(plan.x,height,plan.y)
				var scores := geo.screen(data.geometry_bands,offset)
				var accepted := true
				var clear := 0
				for band: Dictionary in scores:
					clear += int(band.clear)*(int(band.to)-int(band.from)+1)
					if band.in_range == 0 or band.clear != band.in_range or band.kiln_overlap: accepted = false
				var row := {"id":"V3_%d_%d_%d"%[percent,bearing,roundi(height*100)],"arm":[offset.x,offset.y,offset.z],
					"length_m":plan.length(),"clear":clear,"accepted":accepted,"bands":scores}
				arms.append(row)
				if accepted: survivors.append(row)
	survivors.sort_custom(func(a,b):
		if a.clear != b.clear: return a.clear>b.clear
		if a.length_m != b.length_m: return a.length_m<b.length_m
		return a.arm[1]<b.arm[1])
	return {"screen":arms,"survivors":survivors.slice(0,6)}

func variants(screen: Dictionary) -> Array:
	var out := [{"id":"V0"},{"id":"V1"},{"id":"V2","arm":[3.4,5.8,-7.0]}]
	for arm: Dictionary in screen.survivors: out.append({"id":arm.id,"arm":arm.arm})
	for eta: String in ["scheduled","geometric"]: out.append({"id":"V4_"+eta,"eta":eta})
	out.append({"id":"V5","guard":true})
	for variant: Dictionary in out.duplicate():
		if not variant.has("arm"): continue
		for eta: String in ["scheduled","geometric"]:
			out.append({"id":"V6_"+variant.id+"_"+eta,"arm":variant.arm,"eta":eta})
		out.append({"id":"V6_"+variant.id+"_guard","arm":variant.arm,"guard":true})
	out.append({"id":"V7_priority","priority":true})
	return out

func measure(variant: Dictionary, panel: String, ticket: String, waves: Array, config: Dictionary, seed_value := -1) -> Dictionary:
	var opts := variant.merged(config)
	var control_key := JSON.stringify([ticket,config.contact,config.timing,opts.get("priority",false),seed_value])
	var baseline_opts := opts.duplicate()
	baseline_opts.help = false
	var result: Dictionary
	var baseline: Dictionary
	if not controls.has(control_key):
		baseline = sim.run(waves,baseline_opts,seed_value)
		if seed_value < 0: controls[control_key] = baseline
		if not config.help or config.los=="blocked": result = baseline
	if result.is_empty():
		result = controls[control_key] if (not config.help or config.los=="blocked") else sim.run(waves,opts,seed_value,variant.has("eta"))
	var delta := {"floor":0,"per_tick":0,"at_strikes":0}
	if config.help:
		if seed_value < 0: baseline = controls[control_key]
		delta = Raid.south_delta(result,baseline)
	var eta_events: Array = result.events.filter(func(row): return row.event=="help_declined")
	var row := {"variant":variant.id,"panel":panel,"ticket_id":ticket,"contact":config.contact,"los":config.los,
		"timing":config.timing,"help":config.help,"passed":result.passed,"floor":result.floor,"worst_gate":result.worst_gate,
		"floors":result.floors,"wave_ms":result.waves.map(func(w):return w.time_ms),"time_ms":result.time_ms,
		"help_shots":result.help_shots,"declines":result.declines,"south_delta":delta,
		"first_failure":result.first_failure,"max_own_wait_ms":result.max_own_wait_ms,
		"turn_back_ms":result.turn_back_ms,"own_gate_shots_during_help":result.own_gate_shots_during_help}
	if not eta_events.is_empty(): row["decline_events"] = eta_events
	return row

func reduced() -> Array:
	var row := {"help":true,"los":"assumed_clear","timing":"flight","contact":data.combat.poor}
	return [measure({"id":"V0"},"native","N02",data.orders.native.N02,row),
		measure({"id":"V2","arm":[3.4,5.8,-7.0]},"chain","C01",data.orders.chains.C01,row)]

func full(screen: Dictionary) -> Dictionary:
	var results := []
	for variant: Dictionary in variants(screen):
		print("L50_SWEEP_VARIANT ",variant.id)
		for panel: String in ["native","chains"]:
			for ticket: String in data.orders[panel]:
				for contact: float in [data.combat.normal,data.combat.poor]:
					for los: String in LOS:
						for timing: String in TIMINGS:
							for help: bool in [false,true]:
								results.append(measure(variant,panel,ticket,data.orders[panel][ticket],
									{"contact":contact,"los":los,"timing":timing,"help":help}))
	var seeded := []
	print("L50_SWEEP_SEEDS")
	for label: int in data.combat.seeds:
		for panel: String in ["native","chains"]:
			for ticket: String in data.orders[panel]:
				for draw in 48:
					var ticket_seed := 0
					for byte: int in ticket.to_utf8_buffer(): ticket_seed = (ticket_seed*31+byte) & 0xffffffff
					var stream := (label ^ ticket_seed ^ ((draw+1)*2654435761)) & 0xffffffff
					var row := measure({"id":"V0"},panel,ticket,data.orders[panel][ticket],
						{"contact":data.combat.poor,"los":"assumed_clear","timing":"at_shot","help":true},stream)
					row.merge({"seed":label,"draw":draw,"stream":stream})
					seeded.append(row)
	return {"rows":results,"seeded":seeded}
