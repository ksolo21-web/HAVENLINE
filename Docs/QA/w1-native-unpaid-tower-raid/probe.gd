extends "res://tests/qa_t11_basic_placement.gd"

func writer(_profile:String)->void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2"]:open_site(id)
	field.actor.global_position=Vector3(0,0,0)
	var raid=field.encounters.raids
	verify("final camp stage exposes a tower offer without owning it",field.field_env.perimeter_stage==3 and field.inventory.offer_open("watchtower") and not field.inventory.complete("watchtower"))
	var start:float=raid.clock.seconds_left
	raid.advance(start-1.)
	verify("quiet clock ticks even before buying the tower",raid.clock.phase=="quiet" and raid.clock.seconds_left==1.)
	raid.advance(1.)
	verify("timer expires inside camp but next warning waits",raid.clock.phase=="quiet" and raid.clock.seconds_left==0.)
	field.actor.global_position=Vector3(45,0,0)
	raid.advance(1.)
	verify("leaving starts a warning while tower is still unpaid",raid.clock.phase=="warning" and raid.clock.seconds_left==300. and not field.inventory.complete("watchtower"))
	verify("real warning event but no raid started yet",field.events.any(func(e):return e.event=="raid_warning") and raid.clock.raids_started==0)
	field.flush_saves()

func placement_cold(_profile:String)->void:
	var raid=field.encounters.raids
	verify("unpaid-tower warning survives an ordinary cold read",not field.inventory.complete("watchtower") and raid.clock.phase=="warning" and raid.clock.seconds_left==300. and not field.persist_blocked)
