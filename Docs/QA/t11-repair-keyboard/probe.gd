extends "res://tests/qa_t11_basic_placement.gd"
const A := "gate-east"
const B := "gate-south"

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
	var control: Button = notice.repair
	var focused := false
	var visited: Array[String] = []
	for i in 24:
		key(KEY_TAB)
		await process_frame
		var owner := root.gui_get_focus_owner()
		if owner == control:
			focused = true
			break
		if owner and not String(owner.name) in visited: visited.append(owner.name)
	key(KEY_ENTER)
	key(KEY_SPACE)
	await process_frame
	field.flush_saves()
	verify("keyboard Tab never focuses the enabled repair control",not focused and control.focus_mode==Control.FOCUS_NONE)
	verify("Enter and Space leave the funded gate damaged",raid.clock.hp(A)==25 and raid.clock.spend.is_empty())
	verify("keyboard fixture did not use touch and has sufficient stock",notice.repair_finger==-1 and field.inventory.carried.wood==2 and field.inventory.carried.stone==2)
	tap(control.get_global_rect().get_center())
	field._checkpoint_lifecycle()
	field.flush_saves()
	verify("touch on same control repairs selected gate once",not field.persist_blocked and raid.clock.hp(A)==26 and raid.clock.hp(B)==25 and raid.clock.spend=={"wood":1,"stone":1})
	report={"focus_visited":visited,"repair_focus_mode":control.focus_mode}

func placement_cold(_profile:String)->void:
	var raid=field.encounters.raids
	verify("cold reopen preserves only touch repair and one debit",not field.persist_blocked and raid.clock.hp(A)==26 and raid.clock.hp(B)==25 and int(raid.clock.spend.get("wood",0))==1 and int(raid.clock.spend.get("stone",0))==1)
