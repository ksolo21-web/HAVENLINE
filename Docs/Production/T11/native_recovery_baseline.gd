extends "res://tests/qa_storage_stream.gd"

const COOKER := "camp_cooker"
const FENCE := "fence-east-north"

func exercise() -> void:
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER]:
		open_site(id)
	var raid = field.encounters.raids
	verify("one owned cooker before raid", field.inventory.build_order.count(COOKER)==1 and field.lakeshore.available)
	raid.clock.advance(raid.clock.FIRST_WARNING_AFTER,true,true,func():return "gate-south")
	raid.clock.begin_attack()
	verify("native damage destroys cooker and fence",raid.damage_site("cooker",28) and raid.damage_site(FENCE,30))
	verify("cooker is unusable at zero HP", not field.lakeshore.available)
	raid.clock.end_attack(false,2800.)
	var q:Dictionary=raid.clock.repair_bill(FENCE)
	field.actor.global_position=raid.sites.repair_position(FENCE)
	var carried_before:Dictionary=field.inventory.carried.duplicate()
	verify("underfunded fence repair does not debit", not raid.sites.repair(FENCE) and field.inventory.carried==carried_before)
	for k:String in q:supply(k,q[k])
	verify("fence repairs at existing 8 wood + 3 stone", q=={"wood":8,"stone":3} and raid.sites.repair(FENCE) and not raid.clock.is_down(FENCE))
	verify("repeat fence UI action cannot debit again",not raid.sites.repair(FENCE) and field.inventory.carried==carried_before)
	q=raid.clock.repair_bill("cooker")
	field.actor.global_position=raid.sites.repair_position("cooker")
	for k:String in q:supply(k,q[k])
	verify("legacy cooker quote includes 5 metal", q=={"wood":12,"stone":8,"metal":5})
	verify("legacy repair restores paid cooker instead of creating a replacement purchase", raid.sites.repair("cooker") and field.lakeshore.available and field.inventory.build_order.count(COOKER)==1)
	field.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	verify("repair spend and original buy remain distinct", not field.persist_blocked and raid.clock.spend == {"wood":20,"stone":11,"metal":5} and field.inventory.paid[COOKER]=={"wood":12,"stone":8})

func inspect_cold() -> void:
	var raid = field.encounters.raids
	verify("fresh process preserves exact legacy repair spend", not field.persist_blocked and raid.clock.spend.size()==3 and int(raid.clock.spend.get("wood",-1))==20 and int(raid.clock.spend.get("stone",-1))==11 and int(raid.clock.spend.get("metal",-1))==5)
	verify("fence and cooker reopen operational without an extra build receipt", not raid.clock.is_down(FENCE) and field.lakeshore.available and field.inventory.build_order.count(COOKER)==1)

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
	print("T11_NATIVE_RECOVERY_BASELINE ",JSON.stringify({"pid":OS.get_process_id(),"checks":checks}))
	quit(1 if checks.is_empty() or checks.values().has(false) else 0)
