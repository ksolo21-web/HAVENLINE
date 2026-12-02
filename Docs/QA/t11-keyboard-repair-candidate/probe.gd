extends "res://tests/qa_t11_basic_placement.gd"
const A := "gate-east"
const B := "gate-south"

func at_site(raid, id:String)->void:
	var position:Vector3=raid.sites.repair_position(id)
	field.actor.global_position=Vector3(position.x,0,position.z)
	field.previous_dry_position=field.actor.global_position
	raid.sites.update_notice(0.)

func stroke(code:Key)->void:
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.physical_keycode=code
		e.keycode=code
		e.pressed=down
		root.push_input(e,true)
		await process_frame

func focus_with_tab(control:Control)->bool:
	for i in 24:
		if root.gui_get_focus_owner()==control: return true
		await stroke(KEY_TAB)
	return root.gui_get_focus_owner()==control

func writer(_profile:String)->void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2"]:open_site(id)
	var raid=field.encounters.raids
	raid.clock.advance(raid.clock.FIRST_WARNING_AFTER,true,true,func():return A)
	raid.clock.begin_attack()
	verify("both gates damaged with one-unit repair bills",raid.damage_site(A,1) and raid.damage_site(B,1) and raid.clock.repair_bill(A)=={"wood":1,"stone":1} and raid.clock.repair_bill(B)==raid.clock.repair_bill(A))
	raid.clock.end_attack(false,2500.)
	at_site(raid,A)
	var notice=raid.sites.notice
	verify("repair initially disabled without funds",notice.repair.visible and notice.repair.disabled)
	await stroke(KEY_TAB)
	verify("Tab does not focus disabled Repair",root.gui_get_focus_owner()!=notice.repair)
	await stroke(KEY_ENTER)
	verify("unfunded keyboard action leaves HP and spend unchanged",raid.clock.hp(A)==25 and raid.clock.spend.is_empty())
	supply("wood",2)
	supply("stone",2)
	at_site(raid,A)
	verify("enabled Repair takes initial Tab focus",await focus_with_tab(notice.repair))
	await stroke(KEY_ENTER)
	verify("Enter repairs only east gate and debits once",raid.clock.hp(A)==26 and raid.clock.hp(B)==25 and raid.clock.spend=={"wood":1,"stone":1})
	await stroke(KEY_ENTER)
	verify("repeated Enter cannot charge again",raid.clock.hp(B)==25 and raid.clock.spend=={"wood":1,"stone":1})
	at_site(raid,B)
	verify("south gate remains reachable by touch",notice.repair.visible and not notice.repair.disabled and raid.sites.repair_target==B)
	tap(notice.repair.get_global_rect().get_center())
	field.flush_saves()
	verify("touch south repairs exactly once",not field.persist_blocked and raid.clock.hp(B)==26 and raid.clock.spend=={"wood":2,"stone":2})

func placement_cold(_profile:String)->void:
	var raid=field.encounters.raids
	verify("cold reopen preserves both repairs and both debits",not field.persist_blocked and raid.clock.hp(A)==26 and raid.clock.hp(B)==26 and int(raid.clock.spend.get("wood",0))==2 and int(raid.clock.spend.get("stone",0))==2)
