extends "res://qa_t11_touch/native_touch_route.gd"
## Separate unpaused comparison, no construction write submitted or made.
var tracking := false
var transitions := []
var prior := {}
var entered_tick := -1

func stock_state() -> Dictionary:
	var inv=world.inventory
	return {"stored":{"wood":inv.stored.wood,"stone":inv.stored.stone},
		"carry":{"wood":inv.carried.wood,"stone":inv.carried.stone},
		"line":{"wood":inv.settlement.line_load.wood,"stone":inv.settlement.line_load.stone},
		"hopper":{"wood":inv.settlement.hoppers.wood,"stone":inv.settlement.hoppers.stone},
		"processed":{"wood":inv.settlement.processed_wood,"stone":inv.settlement.processed_stone}}

func sample_tick() -> void:
	await super()
	if not tracking:
		return
	var now:=stock_state()
	if now!=prior:
		transitions.append({"tick":delta_samples,"pos":str(pos2()),"state":now})
		prior=now
	if entered_tick<0 and pos2().distance_to(Admission.ARRIVAL)<=Admission.RADIUS:
		entered_tick=delta_samples

func writer_route() -> void:
	var fixed:=FileAccess.get_sha256(primary)
	await frames(8)
	if not check("unpaused observer reaches native gate and inner lane via actual pointers",
		await walk("south approach",Vector2(0,4.25),.35)
		and await walk("south inner lane",Vector2(-2.30,4.25),.38)):
		done("ambient")
		return
	var book=world.inventory
	if not check("same named synthetic bundle enters native stored via external fixture API",
		book.collect("qa-native-touch-wood-1","wood") and book.collect("qa-native-touch-wood-2","wood")
		and book.collect("qa-native-touch-stone-1","stone") and book.deposit("wood",2) and book.deposit("stone",1)):
		done("ambient")
		return
	prior=stock_state()
	transitions.append({"tick":delta_samples,"pos":str(pos2()),"state":prior})
	tracking=true
	check("actual native route enters exterior arrival",await walk("unpaused exterior arrival",Admission.ARRIVAL,.24))
	await frames(76)
	var first_entry_tick:=entered_tick
	var early_line:=false
	for row: Dictionary in transitions:
		if row.tick<first_entry_tick and (row.state.stored.wood<2 or row.state.stored.stone<1) and (row.state.line.wood>0 or row.state.line.stone>0):
			early_line=true
	check("native feeder launches stored stock into a typed line before first arrival",early_line and first_entry_tick>=0)
	check("stationary QA shelter remains unavailable, no debit or file change",
		admission.reason=="stored shortage" and admission.trips==0 and adapter.live.qa_single_completed.is_empty()
		and FileAccess.get_sha256(primary)==fixed)
	done("ambient",{"first_arrival_occupancy_tick":first_entry_tick,"stock_transitions":transitions,
		"fixture_work_paused":false,"admission_reason":admission.reason,"completed_primary":FileAccess.get_sha256(primary)})
