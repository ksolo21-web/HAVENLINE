extends "res://tests/qa_t11_basic_placement.gd"
const GATE := "gate-east"

func no_raid_damage(raids) -> bool:
	return raids.clock.condition.is_empty() and raids.clock.repair_bill(GATE).is_empty() and raids.clock.spend.is_empty()

func writer(_profile:String)->void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER,"watchtower"]:open_site(id)
	var raid=field.encounters.raids
	field.actor.global_position=Vector3(45,0,0)
	raid.advance(raid.clock.FIRST_WARNING_AFTER)
	verify("armed native camp starts a 300 second warning without raid members",raid.clock.phase=="warning" and raid.clock.seconds_left==300. and raid.clock.raids_started==0 and not field.enemies.any(func(e):return e.raid_member))
	verify("warning blocks damage to east gate and cooker and creates no bill",not raid.damage_site(GATE,1) and not raid.damage_site("cooker",28) and no_raid_damage(raid))
	raid.advance(299.)
	verify("299 active seconds later camp remains undamaged and no attack has begun",raid.clock.phase=="warning" and raid.clock.seconds_left==1. and raid.clock.raids_started==0 and no_raid_damage(raid))
	field._checkpoint_lifecycle()
	field.flush_saves()
	verify("warning checkpoint writes successfully",not field.persist_blocked)
	report={"phase":raid.clock.phase,"remaining":raid.clock.seconds_left,"entrance":raid.clock.entrance}

func placement_cold(_profile:String)->void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	var raid=field.encounters.raids
	verify("cold reopen restores 1 second warning with entire camp still undamaged",not field.persist_blocked and raid.clock.phase=="warning" and is_equal_approx(raid.clock.seconds_left,1.) and raid.clock.raids_started==0 and no_raid_damage(raid))
	var targeted:String=raid.clock.entrance
	raid.advance(1.)
	verify("remaining active second launches the first three native raiders",raid.clock.phase=="attack" and raid.clock.raids_started==1 and field.enemies.filter(func(e):return e.raid_member).size()==3)
	verify("the same damage API responds only after attack begins",raid.damage_site(targeted,1) and raid.clock.hp(targeted)==25 and raid.clock.repair_bill(targeted)=={"wood":1,"stone":1})
	report={"phase":raid.clock.phase,"raiders":field.enemies.filter(func(e):return e.raid_member).size(),"damaged":targeted}
