extends "res://tests/qa_storage_stream.gd"

const COOKER := "camp_cooker"
const Save := preload("res://field_save.gd")

func exercise() -> void:
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER]:
		open_site(id)
	var raid = field.encounters.raids
	raid.clock.advance(raid.clock.FIRST_WARNING_AFTER,true,true,func():return "gate-south")
	raid.clock.begin_attack()
	verify("native damage destroys cooker", raid.damage_site("cooker",28) and raid.clock.is_down("cooker"))
	raid.clock.end_attack(false,2800.)
	var q:Dictionary = raid.clock.repair_bill("cooker")
	field.actor.global_position = raid.sites.repair_position("cooker")
	for k:String in q: supply(k,q[k])
	field._persist_world()
	var primary: String = field.field_save.directory.path_join(Save.PRIMARY)
	var hash_before := FileAccess.get_sha256(primary)
	verify("funded wreck baseline committed", not hash_before.is_empty() and not field.persist_blocked and field.last_good.carried == field.inventory.carried)
	var before: Dictionary = field.inventory.carried.duplicate()
	var lock: String = field.field_save.directory.path_join(Save.LOCK)
	var marker_path := lock.path_join("owner-" + str(OS.get_process_id()))
	if DirAccess.make_dir_absolute(lock) != OK:
		verify("create disposable held lock", false)
		return
	var marker := FileAccess.open(marker_path,FileAccess.WRITE)
	if marker == null:
		verify("create disposable held lock marker", false)
		DirAccess.remove_absolute(lock)
		return
	marker.close()
	# Once enabled, no frame is advanced before the forced save flush.
	field.set_physics_process(true)
	var accepted: bool = raid.sites.repair("cooker")
	verify("repair reports success and restores availability before save", accepted and field.lakeshore.available and not field.persist_blocked)
	verify("visible runtime debit precedes save", field.inventory.carried.wood == before.wood - int(q.wood) and field.inventory.carried.stone == before.stone - int(q.stone) and field.inventory.carried.metal == before.metal - int(q.metal))
	field.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	verify("save failure blocks progress", field.persist_blocked and field.persist_error == "Field progress paused. Save error %d." % ERR_BUSY)
	verify("save failure restores inventory", field.inventory.carried == before)
	verify("save failure preserves exact journal bytes", FileAccess.get_sha256(primary) == hash_before)
	measurements["live_cooker_available_after_failure"] = field.lakeshore.available
	measurements["live_raid_site_down_after_failure"] = raid.clock.is_down("cooker")
	verify("legacy active scene still shows repaired cooker after save failure", field.lakeshore.available and not raid.clock.is_down("cooker"))
	field.set_physics_process(false)
	DirAccess.remove_absolute(marker_path)
	DirAccess.remove_absolute(lock)

func inspect_cold() -> void:
	var raid = field.encounters.raids
	verify("fresh process sees cooker destroyed and unusable", not field.persist_blocked and raid.clock.is_down("cooker") and not field.lakeshore.available)
	verify("fresh process keeps exact wallet and one build receipt", int(field.inventory.carried.wood)==12 and int(field.inventory.carried.stone)==8 and int(field.inventory.carried.metal)==5 and field.inventory.build_order.count(COOKER)==1)
	verify("failed repair adds no spend", raid.clock.spend.is_empty())

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	var profile:=Session.Profile.new()
	if not profile.configure(args):
		quit(2)
		return
	field=Scene.instantiate()
	root.add_child(field)
	current_scene=field
	await physics_frame
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	if "--cold" in args: inspect_cold()
	else: exercise()
	await Session.drain_field_audio(self,field)
	print("T11_NATIVE_REPAIR_SAVE_FAILURE ",JSON.stringify({"pid":OS.get_process_id(),"checks":checks,"measurements":measurements}))
	quit(1 if checks.is_empty() or checks.values().has(false) else 0)
