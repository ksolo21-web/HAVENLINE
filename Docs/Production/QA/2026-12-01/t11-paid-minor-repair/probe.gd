extends "res://tests/qa_t11_basic_placement.gd"

const Candidate=preload("res://t11/partial_repair_projection.gd")
const Save=preload("res://field_save.gd")
const Native=preload("res://field_inventory.gd")

func stage(damage: int) -> void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER]: open_site(id)
	var raid=field.encounters.raids
	raid.clock.advance(raid.clock.FIRST_WARNING_AFTER,true,true,func():return "gate-south")
	raid.clock.begin_attack()
	verify("damage uses the native raid path on a paid cooker",raid.damage_site("cooker",damage) and raid.clock.hp("cooker")==28-damage)
	raid.clock.end_attack(false,2800.)
	supply("wood",7)
	supply("stone",7)
	field._persist_world()

func writer(profile: String) -> void:
	var minor:bool="--minor-damage" in OS.get_cmdline_user_args()
	await stage(2 if minor else 14)
	var expected:Dictionary= {"wood":1,"stone":1} if minor else {"wood":3,"stone":2}
	var before:Dictionary=field.inventory.snapshot()
	var old:Dictionary=before.duplicate(true)
	var raid=field.encounters.raids
	var primary:=profile.path_join(Save.PRIMARY)
	var file_hash:=FileAccess.get_sha256(primary)
	verify("the funded damaged baseline is a native verified checkpoint",not file_hash.is_empty() and not field.persist_blocked and before.world.pack.raid.condition.cooker==(26 if minor else 14))
	var revision:String=field.field_save.revision
	var quote:Dictionary=Candidate.intent(before,revision)
	verify("partial quote reflects exact paid price, not the legacy rule",quote.get("bill",{"invalid":1})==expected and not expected.is_empty())
	verify("same damage and price on a different journal revision cannot reuse confirmation",Candidate.prepare(before,"later journal".sha256_text(),quote).status=="stale")
	var result:Dictionary=Candidate.prepare(before,revision,quote)
	verify("native snapshot projection is ready and does not change live values",result.status=="ready" and before==old and field.inventory.snapshot()==old and FileAccess.get_sha256(primary)==file_hash)
	if result.status!="ready": return
	var pending:Dictionary=result.snapshot
	verify("postcondition changes only the target condition and exact native repair spending",pending.world.pack.raid.condition.is_empty() and pending.world.pack.raid.repair_spend==expected and pending.paid==before.paid and pending.build_order==before.build_order and pending.stored==before.stored and pending.carried.wood==before.carried.wood-expected.wood and pending.carried.stone==before.carried.stone-expected.stone)
	var legacy:Dictionary=before.duplicate(true)
	legacy.world.pack.raid.condition.cooker=13
	verify("a confirmation for a different HP is stale",Candidate.prepare(legacy,revision,quote).status=="stale")
	legacy.world.pack.raid.condition.cooker=0
	verify("a destroyed cooker cannot be repaired by this path",Candidate.prepare(legacy,revision,quote).status=="unavailable")
	legacy.world.pack.raid.condition.cooker=28
	verify("a healthy cooker cannot be charged or repaired",Candidate.prepare(legacy,revision,quote).status=="unavailable")
	legacy=before.duplicate(true)
	legacy.build_order.erase(COOKER)
	verify("missing paid build cannot repair",Candidate.prepare(legacy,revision,quote).status=="unavailable")
	if not expected.is_empty():
		legacy=before.duplicate(true)
		legacy.carried.wood=int(expected.wood)-1
		verify("short stock cannot project a partial debit",Candidate.prepare(legacy,revision,quote).status=="short" and legacy.carried.wood==int(expected.wood)-1)
		legacy=pending.duplicate(true)
		legacy.world.pack.raid.repair_spend={}
		var negative:=Native.new()
		negative.configure(field.inventory.configured_costs)
		verify("native conservation rejects debit without corresponding spend",not negative.restore(legacy))
		legacy=pending.duplicate(true)
		legacy.carried=before.carried.duplicate(true)
		verify("native conservation rejects spend without corresponding debit",not negative.restore(legacy))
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
	verify("competing journal lock leaves old bytes and native scene unrepaired",save.commit(book)==ERR_BUSY and FileAccess.get_sha256(primary)==file_hash and raid.clock.hp("cooker")==quote.hp and field.inventory.carried==before.carried)
	DirAccess.remove_absolute(marker_path)
	DirAccess.remove_absolute(lock)
	verify("authoritative native journal stores HP and deduction in one write",save.commit(book)==OK and FileAccess.get_sha256(primary)!=file_hash and save.committed_state.world.pack.raid.condition.is_empty() and save.committed_state.carried==pending.carried)
	verify("same confirmation cannot charge the repaired site again",Candidate.prepare(save.committed_state,save.revision,quote).status=="unavailable")
	report={"carried":pending.carried,"spend":expected,"journal":FileAccess.get_sha256(primary)}
	var f:=FileAccess.open(profile.path_join("partial-repair.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(report))
	f.close()

func same_counts(actual:Dictionary, expected:Dictionary) -> bool:
	return actual.size()==expected.size() and expected.keys().all(func(key):return actual.has(key) and int(actual[key])==int(expected[key]))

func placement_cold(profile: String) -> void:
	var p:=profile.path_join("partial-repair.json")
	if not FileAccess.file_exists(p):
		verify("previous writer completed",false)
		return
	report=JSON.parse_string(FileAccess.get_file_as_string(p))
	var raid=field.encounters.raids
	verify("a fresh real game process reloads a full-health available cooker",not field.persist_blocked and raid.clock.hp("cooker")==28 and field.lakeshore.available and FileAccess.get_sha256(profile.path_join(Save.PRIMARY))==report.journal)
	verify("the same reload preserves exact pack, spend and original construction receipt",same_counts(field.inventory.carried,report.carried) and same_counts(raid.clock.spend,report.spend) and field.inventory.build_order.count(COOKER)==1)
