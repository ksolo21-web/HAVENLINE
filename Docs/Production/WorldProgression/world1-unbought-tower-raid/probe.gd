extends "res://tests/qa_t11_basic_placement.gd"

func writer(_profile:String) -> void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat"]:
		open_site(id)
	var wave=field.encounters.raids
	var clock=wave.clock
	field.actor.global_position=Vector3(-45.,0.,-42.)
	wave.advance(1200.)
	verify("locked tower before east expansion does not start raid countdown",clock.phase=="quiet" and clock.seconds_left==1200. and not field.inventory.offer_open("watchtower"))
	open_site("expansion_2")
	field.actor.global_position=Vector3(-45.,0.,-42.)
	verify("east expansion exposes tower offer but player has not bought it",field.field_env.perimeter_stage>=3 and field.inventory.offer_open("watchtower") and not field.inventory.complete("watchtower") and not ("watchtower" in field.inventory.build_order))
	verify("real camp entrance is valid when player walks away",wave._camp_unattended() and not wave._pick_entrance().is_empty())
	wave.advance(1199.)
	verify("baseline countdown consumes time before tower is built",clock.phase=="quiet" and is_equal_approx(clock.seconds_left,1.) and not field.inventory.complete("watchtower"))
	wave.advance(1.)
	verify("baseline raises a live warning while tower offer is still unpaid",clock.phase=="warning" and clock.seconds_left==300. and not field.inventory.complete("watchtower"))
	wave.advance(299.)
	verify("native warning does not spawn raiders early",clock.phase=="warning" and clock.raids_started==0)
	wave.advance(1.)
	var live:Array=field.enemies.filter(func(w):return w.raid_member and w.hp>0)
	verify("baseline actually spawns a raid without a paid tower",clock.phase=="attack" and clock.raids_started==1 and live.size()>=2 and not field.inventory.complete("watchtower"))
	report={"tower_offer_open":field.inventory.offer_open("watchtower"),"tower_bought":field.inventory.complete("watchtower"),
		"native_raiders":live.size(),"entrance":clock.entrance,"current_level":field.inventory.settlement.level}
