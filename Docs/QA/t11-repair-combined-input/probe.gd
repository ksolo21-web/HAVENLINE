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

func enter(down:bool)->void:
	var e:=InputEventKey.new()
	e.physical_keycode=KEY_ENTER
	e.keycode=KEY_ENTER
	e.pressed=down
	root.push_input(e,true)

func writer(_profile:String)->void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2"]:open_site(id)
	var raid=field.encounters.raids
	raid.clock.advance(raid.clock.FIRST_WARNING_AFTER,true,true,func():return A)
	raid.clock.begin_attack()
	verify("both gates have matching repair bills",raid.damage_site(A,1) and raid.damage_site(B,1) and raid.clock.repair_bill(A)=={"wood":1,"stone":1} and raid.clock.repair_bill(B)==raid.clock.repair_bill(A))
	raid.clock.end_attack(false,2500.)
	supply("wood",2)
	supply("stone",2)
	at_site(raid,A)
	var notice=raid.sites.notice
	verify("Tab focuses funded east control",await focus_with_tab(notice.repair))
	enter(true)
	verify("Enter down has not charged",raid.clock.spend.is_empty())
	at_site(raid,B)
	verify("target changed to funded south gate",raid.sites.repair_target==B and not notice.repair.disabled)
	enter(false)
	var changed:bool=not raid.clock.spend.is_empty()
	print("REPAIR_KEY_TARGET ",changed," ",raid.clock.hp(A)," ",raid.clock.hp(B)," focus ",notice.repair.has_focus())
	verify("old Enter release must not repair south",not changed and raid.clock.hp(A)==25 and raid.clock.hp(B)==25)
	if not changed:
		verify("fresh Tab can reach the new target",await focus_with_tab(notice.repair))
		await stroke(KEY_ENTER)
		verify("fresh Enter repairs south once",raid.clock.hp(A)==25 and raid.clock.hp(B)==26 and raid.clock.spend=={"wood":1,"stone":1})
	field._checkpoint_lifecycle()
	field.flush_saves()

func placement_cold(_profile:String)->void:
	var raid=field.encounters.raids
	verify("cold reopen retains only intended south repair and one debit",not field.persist_blocked and raid.clock.hp(A)==25 and raid.clock.hp(B)==26 and int(raid.clock.spend.get("wood",0))==1 and int(raid.clock.spend.get("stone",0))==1)
