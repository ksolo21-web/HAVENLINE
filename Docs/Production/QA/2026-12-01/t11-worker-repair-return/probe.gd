extends "res://tests/qa_t11_basic_placement.gd"
const Crew=preload("res://field_crew.gd")

func writer(profile: String) -> void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER]:open_site(id)
	var inv=field.inventory
	var survivor=field.survivor
	var raid=field.encounters.raids
	var hire:int=inv.survivor_cost
	supply("wood",hire)
	inv.carried.wood-=hire
	Crew.fund_survivor(inv.settlement,hire,hire)
	verify("native survivor is paid and active",field.settlement_loop.recruit_paid_survivor() and survivor.can_defend())
	verify("fixture has wood and stone depot service",inv.storage_open("wood") and inv.storage_open("stone"))
	raid.clock.advance(raid.clock.FIRST_WARNING_AFTER,true,true,func():return "gate-south")
	raid.clock.begin_attack()
	verify("paid cooker starts with partial damage",raid.damage_site("cooker",16) and raid.clock.hp("cooker")==12)
	raid.clock.end_attack(false,2800.)
	var quote:Dictionary=raid.clock.repair_bill("cooker")
	for kind in quote:
		supply(kind,int(quote[kind])+1)
		verify("typed shelf stock available for "+kind,inv.deposit(kind,int(quote[kind])+1))
	field.carry.sync(true)
	field._persist_world()
	field.flush_saves()
	var start:Dictionary=inv.stored.duplicate(true)
	verify("worker reserves legitimate partial repair",survivor._prepare_repair() and survivor.repair_job=="cooker" and survivor.phase=="repair_site")
	verify("worker pack receives only reserved resources",not quote.is_empty() and quote.keys().all(func(k):return inv.stored[k]==start[k]-quote[k] and inv.settlement.worker_load[k]==quote[k]))
	# Force another raid while en route. Synthetic enemy travel is not needed.
	# Warnings use the director's timer; set it ready before the second attack.
	raid.clock.advance(100000.,true,true,func():return "gate-south")
	raid.clock.begin_attack()
	verify("a second native hit destroys the cooker during the job",raid.damage_site("cooker",12) and raid.clock.is_down("cooker") and not field.lakeshore.available)
	raid.clock.end_attack(false,2900.)
	var total_bill:Dictionary=raid.clock.repair_bill("cooker")
	verify("current native path is short on the changed bill",total_bill.keys().any(func(k):return total_bill[k]>inv.settlement.worker_load[k]))
	survivor.actor.global_position=raid.sites.repair_position("cooker")
	survivor._deliver_repair(1./60.)
	verify("native canceled job transitions to bin delivery without repair spend",survivor.repair_job.is_empty() and survivor.phase=="bin_delivery" and raid.clock.spend.is_empty() and raid.clock.is_down("cooker"))
	survivor.actor.global_position=survivor._shelf_apron()
	for t in 40:
		survivor._unload_stream(1./60.)
		if quote.keys().any(func(k):return inv.stored[k]>start[k]-quote[k]) and not survivor.delivery_stream.is_empty():break
	var remainder:Dictionary=inv.settlement.worker_load.duplicate(true)
	verify("interruption happens with a committed return and unlanded packets still in flight",not survivor.delivery_stream.is_empty() and remainder.values().any(func(n):return n>0) and quote.keys().all(func(k):return inv.stored[k]+remainder[k]==start[k]))
	field.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	verify("paused native save retains residual worker load without repair spend",not field.persist_blocked and field.field_save.committed_state.settlement.worker_load==remainder and raid.clock.spend.is_empty())
	report={"bank":start,"partial":inv.stored.duplicate(),"remainder":remainder,"reserved":quote,"journal":FileAccess.get_sha256(profile.path_join(field.FieldSave.PRIMARY))}
	var f:=FileAccess.open(profile.path_join("worker-return.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(report));f.close()

func placement_cold(profile: String) -> void:
	report=JSON.parse_string(FileAccess.get_file_as_string(profile.path_join("worker-return.json")))
	var inv=field.inventory
	var raid=field.encounters.raids
	var survivor=field.survivor
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	var kinds:Array=report.reserved.keys()
	verify("fresh process restores depot and worker balances at the interrupted packet boundary",not field.persist_blocked and FileAccess.get_sha256(profile.path_join(field.FieldSave.PRIMARY))==report.journal and kinds.all(func(k):return inv.stored[k]==int(report.partial[k]) and inv.settlement.worker_load[k]==int(report.remainder[k])))
	verify("cold restore independently rebuilds native bin delivery with no stale job",survivor.phase=="bin_delivery" and survivor.repair_job.is_empty() and not survivor.unload_packets.is_empty())
	survivor.actor.global_position=survivor._shelf_apron()
	var conserved:=true
	var wood_reached_bank:=false
	for t in 90:
		survivor._unload_stream(1./60.)
		conserved=conserved and kinds.all(func(k):return inv.stored[k]+inv.settlement.worker_load[k]==int(report.bank[k]))
		if inv.stored.wood==int(report.bank.wood) and inv.settlement.worker_load.wood==0:wood_reached_bank=true
		if survivor.phase!="bin_delivery":break
	verify("every unload step conserves both reserved resources",conserved)
	verify("wood is back on shelf before native dispatch; metal lands once and is not re-reserved",wood_reached_bank and inv.stored.metal==int(report.bank.metal) and inv.settlement.worker_load.metal==0)
	verify("ordinary construction can reserve returned wood, but not for the destroyed cooker",survivor.phase=="assist_plot" and survivor.assisted_plot=="saw_bench" and inv.stored.wood==0 and inv.settlement.worker_load.wood==int(report.bank.wood))
	verify("ordinary worker payment cannot reopen completed cooker offer",not inv.offer_open(COOKER) and not inv.worker_payment(COOKER,"wood",1) and inv.settlement.worker_load.wood==int(report.bank.wood))
	report["after"]={"stock":inv.stored.duplicate(),"worker_load":inv.settlement.worker_load.duplicate(),"new_job":survivor.assisted_plot}
	verify("wreck remains unusable and no material was charged",raid.clock.is_down("cooker") and raid.clock.spend.is_empty() and not field.lakeshore.available and inv.build_order.count(COOKER)==1 and not field.persist_blocked)
