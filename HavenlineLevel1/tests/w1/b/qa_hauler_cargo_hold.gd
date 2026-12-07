extends "res://tests/qa_camp_layout.gd"
## Synthetic zero-HP checkpoint; no enemy damage, recovery, or policy wiring.
const Save = preload("res://field_save.gd")
const Fixture := "res://tests/fixtures/w1_l09_start_v18.json"
const FixturePin := "dfded0cca74438c2c564be4382e9d4c15a7a4e4b60bf37a785e69c6cfcc64859"

func run() -> void:
	var guard:=Save.new()
	var args:=OS.get_cmdline_user_args()
	if not guard.requested(args) or not guard.configure(args) or FileAccess.get_sha256(Fixture)!=FixturePin 		or "--layout-tier" in args:
		quit(2)
		return
	if "--layout-cold" not in args and not WorkshopProfile.install_earned_start(args,9):
		quit(2)
		return
	await super.run()

func inspect_held(token:String, baseline:int, receipts:Array) -> bool:
	var b=field.inventory
	var crew:Dictionary=b.settlement.campaign.crew2
	return not token.is_empty() and crew.job=="deliver" and crew.carry_token==token 		and not field.drops.has(token) and not b.collected.has(token) and token not in crew.receipts 		and b.settlement.worker_carry_token!=token and token not in b.settlement.worker_receipts \
		and b.stored.wood==baseline and crew.receipts==receipts

func live() -> void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	var b=field.inventory
	var worker=field.settlement_loop.second_survivor
	verify("L9 load includes two independent living paid workers",is_instance_valid(worker) and b.settlement.level==9
		and worker.worker_id!=field.survivor.worker_id and b.settlement.campaign.crew2.hp==18 and b.settlement.survivor_hp==18)
	if checks.values().has(false): return
	var crew:Dictionary=b.settlement.campaign.crew2
	var primary_hp:int=b.settlement.survivor_hp
	var primary_receipts:Array=b.settlement.worker_receipts.duplicate()
	var paid:Dictionary=b.paid.duplicate(true)
	var baseline:int=b.stored.wood
	var receipts:Array=crew.receipts.duplicate()
	field.actor.global_position=Vector3(62,0,62)
	var drops:Array=field._make_drops("wood",worker.actor.global_position,1)
	var token:String=drops[0]
	for i in 90:
		field._step_drops(1.0/60.0)
		worker.advance_hauler(1.0/60.0)
		if crew.carry_token==token: break
	verify("actual native pickup moved the generated wood token from ground to hauler",inspect_held(token,baseline,receipts))
	if checks.values().has(false): return
	worker.actor.global_position=worker._shelf_apron()
	if "--living-control" in OS.get_cmdline_user_args():
		verify("living control deposits once through its normal shelf action",
			worker.deliver_hauler_receipt(token) and b.stored.wood==baseline+1 and b.collected.get(token)=="wood"
			and crew.receipts.size()==receipts.size()+1 and not worker.deliver_hauler_receipt(token))
	else:
		crew.hp=0
		field._persist_world()
		field.flush_saves()
		verify("synthetic zero-HP checkpoint accepted by native save writer",not field.persist_blocked)
		verify("zero-HP shelf delivery refuses rather than reassigning the wood",
			not worker.deliver_hauler_receipt(token) and inspect_held(token,baseline,receipts))
		for i in 60: worker.advance_hauler(1.0/60.0)
		verify("advancing a zero-HP hauler leaves its held wood in place",inspect_held(token,baseline,receipts))
		print("HAULER_CUSTODY ",JSON.stringify({"token":token,"baseline":baseline,"receipts":receipts,"primary_receipts":primary_receipts}))
	verify("primary HP and receipts and all paid bills stay untouched",
		b.settlement.survivor_hp==primary_hp and b.settlement.worker_receipts==primary_receipts and b.paid==paid)
	log_entries.append({})

func cold() -> void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	var expected:Dictionary=JSON.parse_string(OS.get_environment("EXPECTED_CUSTODY"))
	var b=field.inventory
	var worker=field.settlement_loop.second_survivor
	verify("native cold load retains zero HP and hides the separate actor",is_instance_valid(worker)
		and b.settlement.campaign.crew2.hp==0 and not worker.actor.visible and not field.persist_blocked)
	verify("cold load retains exactly one unresolved owner and no stock credit",
		inspect_held(expected.token,int(expected.baseline),expected.receipts))
	verify("cold primary worker still lives with its original receipts",b.settlement.survivor_hp==18
		and b.settlement.worker_receipts==expected.primary_receipts)
	log_entries.append({})
