extends "res://tests/qa_t11_basic_placement.gd"

func is_broken()->bool:
	return "--broken" in OS.get_cmdline_user_args()

func writer(_profile:String)->void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2"]:open_site(id)
	supply("wood",5)
	supply("stone",2)
	verify("one stone deposited with the rest carried",field.inventory.deposit("stone",1))
	park(Vector3(1.72,0,1.8))
	var raid=field.encounters.raids
	if is_broken():
		raid.clock.advance(raid.clock.FIRST_WARNING_AFTER,true,true,func():return "gate-east")
		raid.clock.begin_attack()
		verify("native raid destroys the paid furnace",raid.damage_site("furnace",raid.clock.hp("furnace")) and not field.field_env.hearth_fire.fired)
		raid.clock.end_attack(false,2800.)
	else:
		verify("paid furnace control is lit",field.field_env.hearth_fire.fired)
	park(Vector3(15.,0,12.))
	field.player_invulnerability=0.
	field._player_hit(4)
	verify("nonfatal outdoor injury takes exactly four health",field.player_hp==field.MAX_HP-4)
	park(Vector3(1.72,0,1.8))
	var hp:int=field.player_hp
	field._advance_camp_heal(field.CAMP_HEAL_INTERVAL+0.001)
	verify("furnace damage disables ordinary healing; lit control restores health",field.player_hp==(hp if is_broken() else mini(field.MAX_HP,hp+field.CAMP_HEAL_HP)) and count_event("camp_heal")==int(not is_broken()))
	park(Vector3(15.,0,12.))
	field.player_invulnerability=0.
	field._player_hit(field.MAX_HP)
	field.flush_saves()
	verify("fall is durable with original supplies and the paid furnace condition",not field.persist_blocked and field.player_hp==0 and field.reset_time>1. and count_event("player_fall")==1 and stocked() and raid.clock.is_down("furnace")==is_broken())
	report=reading()

func placement_cold(_profile:String)->void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	var raid=field.encounters.raids
	if "--respawned" in OS.get_cmdline_user_args():
		verify("second cold launch keeps full health, all supplies, and furnace damage state",not field.persist_blocked and field.player_hp==field.MAX_HP and field.reset_time==0. and stocked() and raid.clock.is_down("furnace")==is_broken() and count_event("reset")==0)
		report=reading()
		return
	verify("first restart resumes fall from zero HP with no resource loss",not field.persist_blocked and field.player_hp==0 and field.reset_time>0. and stocked() and raid.clock.is_down("furnace")==is_broken())
	for i in 80:
		field._physics_process(1./60.)
		if field.reset_time==0.:break
	verify("native defeat recovery returns to the same camp spot at full health for either furnace state",field.reset_time==0. and field.player_hp==field.MAX_HP and field.actor.global_position.distance_to(Vector3(1.72,0,1.8))<.01 and count_event("reset")==1)
	verify("recovery does not repair furnace or spend any resources",stocked() and raid.clock.is_down("furnace")==is_broken() and field.field_env.hearth_fire.fired!=is_broken() and raid.clock.spend.is_empty())
	field.flush_saves()
	verify("respawn checkpoint accepted",not field.persist_blocked)
	report=reading()

func stocked()->bool:
	return field.inventory.carried.wood==5 and field.inventory.carried.stone==1 and field.inventory.stored.stone==1 and field.inventory.build_order.count("center_hearth")==1

func count_event(id:String)->int:
	return field.events.filter(func(e):return e.event==id).size()

func park(at:Vector3)->void:
	field.actor.global_position=at
	field.previous_dry_position=at
	field.actor.velocity=Vector3.ZERO

func reading()->Dictionary:
	return {"broken":is_broken(),"hp":field.player_hp,"fall_left":field.reset_time,"fire":field.field_env.hearth_fire.fired,"wood_in_pack":field.inventory.carried.wood,"stone_in_pack":field.inventory.carried.stone,"stone_stored":field.inventory.stored.stone,"reset_cues":count_event("reset")}
