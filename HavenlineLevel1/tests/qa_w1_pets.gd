extends "res://tests/qa_level_complete_sequence.gd"

const Service = preload("res://pets/pet_service.gd")
const Inventory = preload("res://field_inventory.gd")
const Settlement = preload("res://field_settlement.gd")
var assists := []

func campaign() -> void:
	var inventory := Inventory.new()
	check(inventory.configure(Settlement.Levels.campaign_offers()),"campaign")
	var service := Service.new(inventory)
	var original := inventory.costs.duplicate(true)
	check(service.owned_pets().is_empty(),"no pre-cache pets")
	for id in Service.catalog.pets:
		var row: Dictionary = Service.catalog.pets[id]
		check(row.world1==(id in ["pet_dog","pet_owl"]) and not row.combo.is_empty(),"availability and combo "+id)
		check(not row.has("power") and not row.has("damage") and not row.has("hp"),"shared budget "+id)
		if not row.world1:
			check(not service.grant_pet(id,"level/3","late") and not service.equip(id),"future lock")
	check(Service.catalog.power.hp==Service.Crew.OWL_HP and Service.catalog.power.damage==1,"owl parity")
	check(not service.grant_pet("pet_dog","GM_ZERO_COST_CLAIM","offline"),"no local bypass")
	for play in ["none","free"]:
		for number in range(1,11):
			var definition := Settlement.Levels.by_ordinal(number)
			var state: Dictionary = Settlement.EMPTY.duplicate(true)
			state.level = number
			state.rescued = true
			state.worker_deliveries = 1
			state.processed_wood = 1
			state.served = maxi(1,definition.customer_demands())
			state.campaign = Settlement.CAMPAIGN.duplicate(true)
			var ids: Array = Settlement.L1_EXIT if number == 1 else definition.exit_conditions().paid.map(definition.purchase_key)
			check(Settlement.current_exit_met(state,ids) and not "pet_" in str(ids) and original==inventory.costs,play+" exit "+str(number))
			if play=="free" and number in [3,7]:
				var pet := "pet_dog" if number==3 else "pet_owl"
				check(service.grant_pet(pet,"level/"+str(number),str(number)) and service.equip(pet),"free cache")
	var cold := Inventory.new()
	cold.configure(Settlement.Levels.campaign_offers())
	check(cold.restore(JSON.parse_string(JSON.stringify(inventory.snapshot()))),"cold wire")
	var restored := Service.new(cold)
	check(restored.active_pet()=="pet_owl" and restored.owned_pets().size()==2,"one selected after restore")
	var legacy := Inventory.new()
	legacy.configure(Settlement.Levels.campaign_offers())
	legacy.settlement.owl_legacy = true
	check(Service.new(legacy).active_pet()=="pet_owl","legacy owl")

func run():
	campaign()
	Session.prepare_headless_fields(self)
	world = Scene.instantiate()
	root.add_child(world)
	Session._prime_headless_models(world.get_instance_id())
	world.set_physics_process(false)
	world.carry.set_physics_process(false)
	world.persist_requested = false
	world.pet_assist.connect(func(pet,action): assists.append([pet,action]))
	var pets = world.pets
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/data/w1_level_complete_grants.json"))
	for n in [3,7]:
		for repeat in 2: pets.confirmed(n,table.levels[str(n)].grants,str(n))
	check(pets.state().receipt.size()==2 and pets.owned_pets().size()==2,"duplicate confirmations")
	var hud = world.opening_hud
	var dock = hud.camp_dock
	for mode in ["Light","Dark"]:
		hud.apply_aurora(mode)
		dock.toggle("Pets")
		check(dock.title.text=="Pets" and dock.commands[0][1]=="pet_dog","sheet "+mode)
		dock.choose("pet_dog")
		check(dock.commands[0][1]=="pet_none","toggle "+mode)
		dock.dismiss(false)
		pets.unequip()
	check(pets.equip("pet_dog") and not world.owl.visible,"dog only")
	var dog = pets.dog
	dog.set_physics_process(false)
	var a:Vector3 = world.actor.position
	dog.position = a+Vector3.RIGHT*3.5
	dog.advance(.1)
	check(dog.state=="follow" and dog.player.current_animation.begins_with("run"),"escort")
	for i in 40: dog.advance(.1)
	check(dog.state=="idle" and dog.player.current_animation.begins_with("idle"),"idle")
	var b := a+Vector3.RIGHT*3
	var wolf = world.encounters._add(b,false,888,a,true)
	wolf.set_physics_process(false)
	world.encounters.raids.clock.phase = "attack"
	wolf.hp=10
	for i in 45:
		dog.advance(.1)
		if dog.state=="recover": break
	check(wolf.hp==8 and assists.size()==2 and dog.state=="recover","two separate contacts")
	for i in 40:
		dog.advance(.1)
		if dog.state=="bite": break
	check(dog.state=="bite","reacquire")
	wolf.position += Vector3.RIGHT*1.9
	for i in 9: dog.advance(.1)
	check(wolf.hp==8 and dog.struck,"miss")
	wolf.position = b
	dog.recall()
	check(not dog.target and dog.state=="recover","recall")
	for i in 50:
		dog.advance(.1)
		if dog.state=="bite": break
	check(dog.apply_enemy_contact(wolf,Service.catalog.power.hp) and dog.state=="fallen","interrupt")
	wolf.hp = 0
	for i in 135: dog.advance(.1)
	check(pets.hp()==Service.catalog.power.hp and dog.state!="fallen","recovery")
	world._place_drop("wood-1","wood",b,b,0.,1.)
	for i in 40: dog.advance(.1)
	check(["pet_dog","work"] in assists and "wood-1" in world.inventory.collected,"return to work")
	check(pets.equip("pet_owl") and not pets.dog and world.owl.eligible_owner(),"switch")
	check(pets.unequip() and pets.active_pet()=="" and not world.owl.eligible_owner(),"unequip")
	await Session.drain_field_audio(self,world)
	world.queue_free()
	await process_frame
	print("PETS ",passed," passed ",failed," failed")
	quit(int(failed>0))
