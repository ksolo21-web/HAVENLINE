extends "res://tests/qa_t11_basic_placement.gd"
const GATE := "gate-east"

func enough()->bool:
	return "--funded" in OS.get_cmdline_user_args()

func writer(_profile:String)->void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2"]:open_site(id)
	var raid=field.encounters.raids
	raid.clock.advance(raid.clock.FIRST_WARNING_AFTER,true,true,func():return GATE)
	raid.clock.begin_attack()
	var max_hp:int=raid.clock.hp(GATE)
	verify("native gate damage makes initial bill 1 wood + 1 stone",raid.damage_site(GATE,1) and raid.clock.repair_bill(GATE)=={"wood":1,"stone":1})
	supply("wood",6 if enough() else 1)
	supply("stone",1)
	var stock:Dictionary=field.inventory.carried
	var initial_wood:int=stock.wood
	var repair_at:Vector3=raid.sites.repair_position(GATE)
	field.actor.global_position=Vector3(repair_at.x,0,repair_at.z)
	field.previous_dry_position=field.actor.global_position
	raid.sites.update_notice(0.)
	var notice=raid.sites.notice
	verify("real repair button enabled at initial price",raid.sites.repair_target==GATE and notice.repair.visible and not notice.repair.disabled)
	var pos:Vector2=notice.repair.get_global_rect().get_center()
	touch(9,pos,true)
	verify("native touch acquires the repair button without spending",notice.repair_finger==9 and stock.wood==initial_wood and raid.clock.spend.is_empty())
	verify("second hit raises held repair to 3 wood + 1 stone",raid.damage_site(GATE,8) and raid.clock.hp(GATE)==max_hp-9 and raid.clock.repair_bill(GATE)=={"wood":3,"stone":1})
	raid.sites.update_notice(0.)
	touch(9,notice.repair.get_global_rect().get_center(),false)
	field._checkpoint_lifecycle()
	field.flush_saves()
	verify("release clears touch and accepts no partial spend",not field.persist_blocked and notice.repair_finger==-1 and (stock.wood==3 and stock.stone==0 if enough() else stock.wood==1 and stock.stone==1))
	verify("funded release charges changed quote; lower stock case stays damaged",raid.clock.hp(GATE)==(max_hp if enough() else max_hp-9) and raid.clock.spend==({"wood":3,"stone":1} if enough() else {}))
	report={"funded":enough(),"max_hp":max_hp,"remaining_hp":raid.clock.hp(GATE),"wood":stock.wood,"stone":stock.stone,"repair_spend":raid.clock.spend}

func placement_cold(_profile:String)->void:
	var raid=field.encounters.raids
	var stock:Dictionary=field.inventory.carried
	verify("cold process retains debit and health outcome with no repeat cue",not field.persist_blocked and int(raid.clock.spend.get("wood",0))==(3 if enough() else 0) and stock.wood==(3 if enough() else 1) and stock.stone==(0 if enough() else 1) and raid.clock.hp(GATE)==int(raid.clock.MAX_HP[GATE])-(0 if enough() else 9) and field.events.filter(func(e):return e.event=="raid_site_repaired").is_empty())
