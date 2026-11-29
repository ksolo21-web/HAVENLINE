extends "res://qa_t11_touch/ambient_competition.gd"
## No reservations or precedence. Extra synthetic stock permits ordinary work
## to claim its wood first. The admission checks the actual residual store.
var immediate_before := {}
var immediate_after := {}
var committed_tick := -1

func sample_tick() -> void:
	var before := {}
	var previous_commit: int=admission.commits
	if tracking and previous_commit==0:
		# Read before awaiting the native tick. Compare with the commit copy;
		# conveyor progress can advance normally before admission observes it.
		before=stock_state()
	await super()
	if previous_commit==0 and admission.commits==1:
		immediate_before=before
		immediate_after=stock_state()
		committed_tick=delta_samples

func accounted(stock: Dictionary,receipt: Dictionary) -> Dictionary:
	var totals := {}
	for kind: String in ["wood","stone"]:
		totals[kind] = stock.stored[kind]+stock.carry[kind]+stock.line[kind]+stock.hopper[kind]+stock.processed[kind]+receipt.get(kind,0)
	return totals

func writer_route() -> void:
	var source_sha:=FileAccess.get_sha256(primary)
	if not check("settlement work unpaused: guarded freeze flag absent",
		not OS.get_cmdline_user_args().has("--t11-freeze-fixture-work")):
		done("unpaused-funded")
		return
	await frames(8)
	if not check("native pointers traverse gate and inner lane from natural restored position",
		await walk("south approach",Vector2(0,4.25),.35)
		and await walk("south inner lane",Vector2(-2.30,4.25),.38)):
		done("unpaused-funded")
		return
	var book=world.inventory
	if not check("exact recipe unchanged, fund extra wood with no reservation; leave carried spare",
		Contract.COST=={"wood":2,"stone":1}
		and book.collect("qa-native-touch-wood-1","wood") and book.collect("qa-native-touch-wood-2","wood")
		and book.collect("qa-native-touch-stone-1","stone") and book.collect("qa-native-touch-conveyor-extra-wood","wood")
		and book.deposit("wood",3) and book.deposit("stone",1) and book.collect("qa-native-touch-spare","wood")):
		done("unpaused-funded")
		return
	var funded:=stock_state()
	check("funded native buckets start at stored 3/1, carried 1/0, typed raw line empty",
		funded.stored=={"wood":3,"stone":1} and funded.carry=={"wood":1,"stone":0} and funded.line=={"wood":0,"stone":0})
	prior=funded
	transitions.append({"tick":delta_samples,"pos":str(pos2()),"state":prior})
	tracking=true
	if not check("real movement reaches exterior arrival",await walk("unpaused funded exterior",Admission.ARRIVAL,.24)):
		done("unpaused-funded")
		return
	var waited:=0
	while admission.commits==0 and waited<100:
		await sample_tick()
		waited+=1
	var first_typed_load := -1
	for row: Dictionary in transitions:
		if row.state.line.wood==1 and row.state.stored.wood==2:
			first_typed_load=row.tick
			break
	check("native automation claims wood before first occupancy and completed spend",
		first_typed_load>=0 and first_typed_load<entered_tick and entered_tick<committed_tick)
	check("live residual suffices at observed admission, no priority or reservation",
		admission.trips==1 and admission.commits==1 and immediate_before.get("stored",{})=={"wood":2,"stone":1}
		and immediate_before.get("line",{}).get("wood")==1)
	if admission.commits!=1:
		check("bounded successful construction from residual native resources",false)
		done("unpaused-funded",{"reason":admission.reason,"stock_transitions":transitions,"first_arrival_tick":entered_tick,
			"trips":admission.trips,"unchanged_primary":FileAccess.get_sha256(primary)==source_sha})
		return
	var receipt: Dictionary=world.inventory.qa_single_completed
	check("atomic stored-only spend does not change carried or the typed cargo",
		Contract.valid_receipt(receipt) and immediate_after.stored=={"wood":0,"stone":0}
		and immediate_after.carry==immediate_before.carry and immediate_after.line==immediate_before.line)
	check("conserve raw stock across stored, carried, native typed conveyor and new explicit sink",
		accounted(funded,{})==accounted(immediate_before,{}) and accounted(funded,{})==accounted(immediate_after,receipt.debits)
		and accountable_native_restore())
	var completion_hash:=FileAccess.get_sha256(primary)
	check("one native journal write captured actual typed load and completion together",
		completion_hash!=source_sha and world.field_save.committed_state.settlement.line_load.wood==1
		and world.field_save.committed_state.get(Contract.FIELD,{})==receipt)
	await frames(12)
	check("continued standing cannot make a second construction write without stopping the native work",
		admission.commits==1 and admission.trips==1 and FileAccess.get_sha256(primary)==completion_hash)
	done("unpaused-funded",{"completed_primary":completion_hash,"writer_pid":OS.get_process_id(),
		"stock_transitions":transitions,"first_typed_load_tick":first_typed_load,"first_arrival_tick":entered_tick,
		"committed_tick":committed_tick,"before_commit":immediate_before,"after_commit":immediate_after,
		"native_typed_line_progress":world.inventory.settlement.line_progress.wood,"fixture_work_paused":false})

func accountable_native_restore() -> bool:
	var Probe=load("res://field_inventory.gd")
	var test_book=Probe.new()
	return test_book.configure(world.inventory.configured_costs) and test_book.restore(world.inventory.snapshot())

func cold_load(before_hash: String) -> void:
	check("cold native state restores unspent carried spare plus one typed conveyor wood alongside completed shelter",
		world.inventory.settlement.line_load.wood==1 and world.inventory.carried.wood==1
		and Contract.valid_receipt(world.inventory.qa_single_completed))
	super(before_hash)
