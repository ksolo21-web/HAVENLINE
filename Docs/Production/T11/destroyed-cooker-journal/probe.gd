extends "res://tests/qa_t11_basic_placement.gd"

const Quote=preload("res://t11/recovery_quote.gd")
const Raid=preload("res://field_raid_director.gd")
const Save=preload("res://field_save.gd")
const Native=preload("res://field_inventory.gd")

func writer(profile: String) -> void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER]: open_site(id)
	var raid=field.encounters.raids
	raid.clock.advance(raid.clock.FIRST_WARNING_AFTER,true,true,func():return "gate-south")
	raid.clock.begin_attack()
	verify("native raid destroys the paid cooker and disables its service",raid.damage_site("cooker",28) and raid.clock.hp("cooker")==0 and not field.lakeshore.available)
	raid.clock.end_attack(false,2800.)
	supply("wood",14)
	supply("stone",10)
	field._persist_world()
	var before:Dictionary=field.inventory.snapshot()
	var primary:=profile.path_join(Save.PRIMARY)
	var file_hash:=FileAccess.get_sha256(primary)
	verify("funded wreck is checkpointed",not file_hash.is_empty() and not field.persist_blocked and before.world.pack.raid.condition.cooker==0)
	var expected:Dictionary=before.paid[COOKER]
	var quote:Dictionary=Quote.quote("cooker",0,28,{},expected)
	verify("T11 replacement uses its original Tier 1 quote, without legacy metal surcharge",expected=={"wood":12,"stone":8} and quote.action=="rebuy" and quote.reset_to_level_one and quote.bill==expected and raid.clock.repair_bill("cooker")=={"wood":12,"stone":8,"metal":5})
	var pending:Dictionary=before.duplicate(true)
	for kind:String in expected:
		pending.carried[kind]-=expected[kind]
	pending.world.pack.raid.repair_spend=expected.duplicate()
	pending.world.pack.raid.condition.erase("cooker")
	verify("projection does not alter live stock, wreck, or original purchase",field.inventory.snapshot()==before and FileAccess.get_sha256(primary)==file_hash and not field.lakeshore.available)
	var negative:=Native.new()
	negative.configure(field.inventory.configured_costs)
	var second_receipt:Dictionary=pending.duplicate(true)
	second_receipt.build_order.append(COOKER)
	verify("a second purchase with the same native offer ID is rejected",not negative.restore(second_receipt))
	var tagged:Dictionary=pending.duplicate(true)
	tagged.world.pack.raid.repair_spend={}
	tagged.world.pack.raid.replacement_spend=expected.duplicate()
	verify("an unregistered replacement ledger does not authorize a debit",not negative.restore(tagged))
	var tag_only:Dictionary=pending.duplicate(true)
	tag_only.world.pack.raid.replacement_epoch=1
	var clock:=Raid.new()
	verify("native raid serialization has no replacement marker",not clock.restore(tag_only.world.pack.raid) or not clock.snapshot().has("replacement_epoch"))
	var save:=Save.new()
	var book:=Native.new()
	book.configure(field.inventory.configured_costs)
	verify("unmodified field inventory validates the projected save",book.restore(pending))
	verify("native save writer adopts exactly the current journal",save.configure(OS.get_cmdline_user_args()))
	var original:=Native.new()
	original.configure(field.inventory.configured_costs)
	verify("native writer reads original journal",save.load_into(original)==OK)
	var lock:=profile.path_join(Save.LOCK)
	var marker_path:=lock.path_join("owner-%d" % OS.get_process_id())
	if DirAccess.make_dir_absolute(lock)!=OK:
		verify("disposable write lock",false)
		return
	var marker:=FileAccess.open(marker_path,FileAccess.WRITE)
	if marker==null:
		verify("disposable write lock marker",false)
		return
	marker.close()
	verify("competing journal lock leaves old bytes and native scene unrepaired",save.commit(book)==ERR_BUSY and FileAccess.get_sha256(primary)==file_hash and raid.clock.hp("cooker")==0 and field.inventory.carried==before.carried)
	DirAccess.remove_absolute(marker_path)
	DirAccess.remove_absolute(lock)
	verify("authoritative native journal stores HP and deduction in one write",save.commit(book)==OK and FileAccess.get_sha256(primary)!=file_hash and save.committed_state.world.pack.raid.condition.is_empty() and save.committed_state.carried==pending.carried)
	verify("a surviving original purchase and repair total do not record a replacement purchase",save.committed_state.build_order.count(COOKER)==1 and not save.committed_state.world.pack.raid.has("replacement_epoch"))
	report={"carried":pending.carried,"spend":expected,"journal":FileAccess.get_sha256(primary)}
	var f:=FileAccess.open(profile.path_join("replacement-probe.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(report))
	f.close()

func same_counts(actual:Dictionary, expected:Dictionary) -> bool:
	return actual.size()==expected.size() and expected.keys().all(func(key):return actual.has(key) and int(actual[key])==int(expected[key]))

func placement_cold(profile: String) -> void:
	var p:=profile.path_join("replacement-probe.json")
	if not FileAccess.file_exists(p):
		verify("previous writer completed",false)
		return
	report=JSON.parse_string(FileAccess.get_file_as_string(p))
	var raid=field.encounters.raids
	verify("a fresh real game process reloads a full-health available cooker",not field.persist_blocked and raid.clock.hp("cooker")==28 and field.lakeshore.available and FileAccess.get_sha256(profile.path_join(Save.PRIMARY))==report.journal)
	verify("the same reload preserves exact pack, spend and original construction receipt",same_counts(field.inventory.carried,report.carried) and same_counts(raid.clock.spend,report.spend) and field.inventory.build_order.count(COOKER)==1)
