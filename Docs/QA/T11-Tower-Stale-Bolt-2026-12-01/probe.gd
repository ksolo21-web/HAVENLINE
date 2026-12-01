extends "res://tests/qa_t11_basic_placement.gd"
const SITE:="tower"

func writer(profile:String)->void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2","watchtower"]: open_site(id)
	var inv=field.inventory
	var enc=field.encounters
	var raid=enc.raids
	var tower=field.defense_tower
	var paid:bool=inv.complete("watchtower")
	verify("native paid tower unlocked",paid)
	for enemy in field.enemies:enemy.hide()
	var target_at:Vector3=Vector3(15.5,0.,-2.4)
	enc.serial+=1
	var wolf=enc._add(target_at,true,enc.serial,target_at)
	wolf.active=true
	wolf.show()
	verify("ambient alpha is a real living tower target outside the fence",enc.outside(target_at,wolf.sanctuary_margin()) and wolf.hp>tower.BOLT_DAMAGE and not wolf.raid_member)
	var hp:int=wolf.hp
	for i in 180:
		tower.advance(1./60.,paid)
		if not tower.flights.is_empty():break
	verify("one native shot is already airborne before tower breaks",tower.flights.size()==1 and count_cue("tower_fire")==1 and wolf.hp==hp)
	if tower.flights.is_empty():return
	var bolt:Node3D=tower.flights[0].mesh
	var pos:=bolt.global_position
	var life:float=tower.flights[0].life
	raid.clock.advance(raid.clock.FIRST_WARNING_AFTER,true,true,func():return "gate-east")
	raid.clock.begin_attack()
	verify("real raid damage destroys the paid tower",raid.damage_site(SITE,raid.clock.hp(SITE)) and raid.clock.is_down(SITE))
	raid.clock.end_attack(false,2800.)
	var bill:Dictionary=raid.clock.repair_bill(SITE)
	for k in bill:supply(k,int(bill[k]))
	field.actor.global_position=raid.sites.repair_position(SITE)
	field._persist_world()
	field.flush_saves()
	var old_tower:bool="--legacy-repair" in OS.get_cmdline_user_args()
	for i in 180:tower.advance(1./60.,paid)
	verify("destroyed tower loses rendering and collision, not the ambient target",not tower.active and not tower.art.visible and tower.guard.collision_layer==0 and is_instance_valid(wolf) and wolf.hp==hp)
	var frozen:bool=is_instance_valid(bolt) and bolt.is_visible_in_tree() and tower.flights.size()==1 and tower.flights[0].mesh==bolt and bolt.global_position==pos and float(tower.flights[0].life)==life
	verify("native bolt still hangs in world after three seconds while tower is down",frozen)
	if old_tower:
		verify("legacy repair is accepted and leaves the same prior shot outstanding",raid.sites.repair(SITE) and not raid.clock.is_down(SITE) and tower.flights[0].mesh==bolt)
		field.flush_saves()
		for i in 130:
			tower.advance(1./60.,paid)
			if count_cue("tower_hit")>0:break
		verify("old projectile hits after repair before the tower fires another one",count_cue("tower_hit")==1 and count_cue("tower_fire")==1 and wolf.hp==hp-tower.BOLT_DAMAGE and tower.flights.is_empty())
	field.flush_saves()
	report={"repaired":old_tower,"frozen":frozen,"bolt_life":life,"before_hp":hp,"trace_hp":wolf.hp,"fire":count_cue("tower_fire"),"hit":count_cue("tower_hit")}
	var f:=FileAccess.open(profile.path_join("tower-old-arrow.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(report))
	f.close()

func placement_cold(profile:String)->void:
	report=JSON.parse_string(FileAccess.get_file_as_string(profile.path_join("tower-old-arrow.json")))
	var raid=field.encounters.raids
	var tower=field.defense_tower
	var paid:bool=field.inventory.complete("watchtower")
	verify("reopen has no outstanding projectile to revive",not field.persist_blocked and tower.flights.is_empty() and count_cue("tower_fire")==0 and count_cue("tower_hit")==0)
	verify("reopen preserves the tower repair or destruction result",paid and raid.clock.is_down(SITE)!=report.repaired)

func count_cue(event:String)->int:
	return field.events.filter(func(e):return e.event==event).size()
