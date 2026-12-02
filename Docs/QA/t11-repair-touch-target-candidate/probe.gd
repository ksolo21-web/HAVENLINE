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
	verify("both gates have matching funded bills",raid.damage_site(A,1) and raid.damage_site(B,1) and raid.clock.repair_bill(A)=={"wood":1,"stone":1} and raid.clock.repair_bill(B)==raid.clock.repair_bill(A))
	supply("wood",2)
	supply("stone",2)
	at_site(raid,A)
	var notice=raid.sites.notice
	var pos:Vector2=notice.repair.get_global_rect().get_center()
	touch(9,pos,true)
	verify("east gesture captures stable target ID without paying",notice.repair_finger==9 and notice.repair_touch_target==A and raid.clock.spend.is_empty())
	if changes():
		at_site(raid,B)
		verify("target change invalidates gesture even for the same cost",notice.repair_target_id==B and notice.repair_finger==9 and notice.repair_touch_target.is_empty())
		touch(9,pos,false)
		verify("stale release repairs neither gate and spends nothing",raid.clock.hp(A)==25 and raid.clock.hp(B)==25 and raid.clock.spend.is_empty())
		touch(10,pos,true)
		touch(10,pos,false)
	else:
		touch(9,pos,false)
	field._checkpoint_lifecycle()
	field.flush_saves()
	var chosen:=B if changes() else A
	verify("fresh chosen tap repairs exactly one site and pays once",raid.clock.hp(chosen)==26 and raid.clock.hp(A if changes() else B)==25 and raid.clock.spend=={"wood":1,"stone":1})
	touch(9,pos,false)
	verify("duplicate release cannot spend twice",raid.clock.spend=={"wood":1,"stone":1})

func placement_cold(_profile:String)->void:
	var raid=field.encounters.raids
	verify("restart retains only the intended repair and debit",not field.persist_blocked and raid.clock.hp(A)==(25 if changes() else 26) and raid.clock.hp(B)==(26 if changes() else 25) and int(raid.clock.spend.get("wood",0))==1 and int(raid.clock.spend.get("stone",0))==1)
