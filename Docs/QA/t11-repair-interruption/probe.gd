extends "res://tests/qa_t11_basic_placement.gd"
const A := "gate-east"
const B := "gate-south"

func changes()->bool:
	return "--retarget" in OS.get_cmdline_user_args()

func at_site(raid, id:String)->void:
	var position:Vector3=raid.sites.repair_position(id)
	field.actor.global_position=Vector3(position.x,0,position.z)
	field.previous_dry_position=field.actor.global_position
	raid.sites.update_notice(0.)

func writer(_profile:String)->void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2"]:open_site(id)
	var raid=field.encounters.raids
	raid.clock.advance(raid.clock.FIRST_WARNING_AFTER,true,true,func():return A)
	raid.clock.begin_attack()
	verify("both gates damaged and have the same price",raid.damage_site(A,1) and raid.damage_site(B,1) and raid.clock.repair_bill(A)=={"wood":1,"stone":1} and raid.clock.repair_bill(B)==raid.clock.repair_bill(A))
	raid.clock.end_attack(false,2500.)
	supply("wood",2)
	supply("stone",2)
	at_site(raid,A)
	var notice=raid.sites.notice
	verify("east gate repair initially enabled",raid.sites.repair_target==A and notice.repair.visible and not notice.repair.disabled)
	var pos:Vector2=notice.repair.get_global_rect().get_center()
	touch(9,pos,true)
	verify("east gate touch captured without debit",notice.repair_finger==9 and raid.clock.spend.is_empty())
	var pause:bool="--pause" in OS.get_cmdline_user_args()
	if pause:
		field.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	else:
		cancel_touch(pos,9)
	verify("interruption drops the captured repair pointer",notice.repair_finger==-1)
	touch(9,pos,false)
	verify("old release spends nothing and leaves the east gate damaged",raid.clock.spend.is_empty() and raid.clock.hp(A)==25 and field.inventory.carried.wood==2 and field.inventory.carried.stone==2)
	at_site(raid,A)
	var button:Vector2=notice.repair.get_global_rect().get_center()
	tap(button,11)
	var intended_outcome:String=A
	field._checkpoint_lifecycle()
	field.flush_saves()
	var stock:Dictionary=field.inventory.carried
	verify("release repairs currently selected gate once at unchanged price",not field.persist_blocked and notice.repair_finger==-1 and stock.wood==1 and stock.stone==1 and raid.clock.spend=={"wood":1,"stone":1} and raid.clock.hp(intended_outcome)==26 and raid.clock.hp(A if changes() else B)==25)
	touch(9,pos,false)
	verify("duplicate release cannot repair the other gate",raid.clock.spend=={"wood":1,"stone":1} and raid.clock.hp(A if changes() else B)==25)
	report={"interruption":"pause" if pause else "cancel","east_hp":raid.clock.hp(A),"south_hp":raid.clock.hp(B),"spent":raid.clock.spend}

func placement_cold(_profile:String)->void:
	var raid=field.encounters.raids
	var stock:Dictionary=field.inventory.carried
	verify("cold reopen preserves only the actual repaired gate and one debit",not field.persist_blocked and raid.clock.hp(A)==(25 if changes() else 26) and raid.clock.hp(B)==(26 if changes() else 25) and stock.wood==1 and stock.stone==1 and int(raid.clock.spend.get("wood",0))==1 and int(raid.clock.spend.get("stone",0))==1)
