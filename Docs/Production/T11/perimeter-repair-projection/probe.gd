extends "res://tests/qa_t11_basic_placement.gd"

const Repair=preload("res://t11/partial_repair_projection.gd")
const Save=preload("res://field_save.gd")
const Native=preload("res://field_inventory.gd")
const GATE:="gate-south"
const FENCE:="fence-east-north"

func writer(profile:String) -> void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER]: open_site(id)
	var raid=field.encounters.raids
	raid.clock.advance(raid.clock.FIRST_WARNING_AFTER,true,true,func():return GATE)
	raid.clock.begin_attack()
	verify("the native raid breaches two different perimeter sites",raid.damage_site(GATE,26) and raid.damage_site(FENCE,30) and raid.clock.is_down(GATE) and raid.clock.is_down(FENCE))
	raid.clock.end_attack(false,2800.)
	supply("wood",16)
	supply("stone",8)
	field._persist_world()
	var primary:=profile.path_join(Save.PRIMARY)
	var before_hash:=FileAccess.get_sha256(primary)
	var before:Dictionary=field.inventory.snapshot()
	var revision:String=field.field_save.revision
	var gate_quote:=Repair.intent(before,revision,GATE)
	var fence_quote:=Repair.intent(before,revision,FENCE)
	verify("zero-HP perimeter quotations match the native two distinct prices",gate_quote.get("bill")=={"wood":7,"stone":3} and fence_quote.get("bill")=={"wood":8,"stone":3} and gate_quote.bill==raid.clock.repair_bill(GATE) and fence_quote.bill==raid.clock.repair_bill(FENCE))
	verify("unknown IDs, undamaged cooker and furnace are never admitted through this path",Repair.intent(before,revision,"x").is_empty() and Repair.intent(before,revision).is_empty() and Repair.intent(before,revision,"furnace").is_empty())
	var unavailable:Dictionary=before.duplicate(true)
	unavailable.build_order.erase("center_hearth")
	verify("a perimeter without the paid hearth is rejected",Repair.intent(unavailable,revision,GATE).is_empty())
	var short:Dictionary=before.duplicate(true)
	short.carried.stone=2
	verify("not enough stone leaves both breaches and all wood alone",Repair.prepare(short,revision,gate_quote).status=="short" and short.world.pack.raid.condition.size()==2 and short.carried.wood==before.carried.wood)
	var projected:=Repair.prepare(before,revision,gate_quote)
	var book:=Native.new()
	book.configure(field.inventory.configured_costs)
	verify("gate-only projection conserves resources in native validation",projected.status=="ready" and book.restore(projected.snapshot) and projected.snapshot.world.pack.raid.condition=={FENCE:0} and projected.snapshot.world.pack.raid.repair_spend==gate_quote.bill)
	if checks.values().has(false): return
	var save:=Save.new()
	var original:=Native.new()
	original.configure(field.inventory.configured_costs)
	verify("independent native writer attaches only to the disposable save",save.configure(OS.get_cmdline_user_args()) and save.load_into(original)==OK and save.revision==revision)
	var lock:=profile.path_join(Save.LOCK)
	var owner:=lock.path_join("owner-%d"%OS.get_process_id())
	if DirAccess.make_dir_absolute(lock)!=OK:
		verify("temporary competing lock created",false)
		return
	var marker:=FileAccess.open(owner,FileAccess.WRITE)
	if marker==null:
		verify("temporary competing lock owner created",false)
		return
	marker.close()
	verify("lock rejection keeps both live breaches, original journal bytes and balances",save.commit(book)==ERR_BUSY and FileAccess.get_sha256(primary)==before_hash and field.inventory.snapshot()==before and raid.clock.is_down(GATE) and raid.clock.is_down(FENCE))
	DirAccess.remove_absolute(owner)
	DirAccess.remove_absolute(lock)
	verify("one successful native commit closes only the chosen gate and debits once",save.commit(book)==OK and FileAccess.get_sha256(primary)!=before_hash and save.committed_state.carried.wood==before.carried.wood-7 and save.committed_state.carried.stone==before.carried.stone-3)
	verify("same gate intent cannot spend again",Repair.prepare(save.committed_state,save.revision,gate_quote).status=="unavailable")
	verify("old fence confirmation cannot spend against the next journal even at identical fence HP",Repair.prepare(save.committed_state,save.revision,fence_quote).status=="stale")
	var fresh_quote:=Repair.intent(save.committed_state,save.revision,FENCE)
	var fresh:=Repair.prepare(save.committed_state,save.revision,fresh_quote)
	verify("a new fence quote remains usable and preserves cumulative distinct debits in projection",fresh.status=="ready" and fresh.snapshot.world.pack.raid.condition.is_empty() and fresh.snapshot.world.pack.raid.repair_spend=={"wood":15,"stone":6})
	report={"sha":FileAccess.get_sha256(primary),"wood":save.committed_state.carried.wood,"stone":save.committed_state.carried.stone}
	var file:=FileAccess.open(profile.path_join("perimeter-repair.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(report))
	file.close()

func placement_cold(profile:String) -> void:
	var p:=profile.path_join("perimeter-repair.json")
	if not FileAccess.file_exists(p):
		verify("writer completed",false)
		return
	report=JSON.parse_string(FileAccess.get_file_as_string(p))
	var raid=field.encounters.raids
	verify("fresh launch restores the paid gate closed to attack damage and the fence still breached",not field.persist_blocked and raid.clock.hp(GATE)==26 and raid.clock.is_down(FENCE) and FileAccess.get_sha256(profile.path_join(Save.PRIMARY))==report.sha)
	verify("cold restart restores only the gate bill and retains the full camp ownership",raid.clock.spend.size()==2 and int(raid.clock.spend.wood)==7 and int(raid.clock.spend.stone)==3 and field.inventory.carried.wood==int(report.wood) and field.inventory.carried.stone==int(report.stone) and field.inventory.build_order.count("center_hearth")==1)
