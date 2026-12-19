extends "res://tests/qa_world_orders.gd"

const Events = preload("res://campaign/milestones.gd")
const Records = preload("res://campaign/records.gd")
const Siege = preload("res://campaign/siege.gd")
const Clock = preload("res://field_raid_director.gd")
const Looks = preload("res://campaign/wardrobe.gd")
const Store = preload("res://store/store_service.gd")

func _initialize() -> void:
	book = read(JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/w1_l10_start_v18.json")))
	check(book != null,"real v18 fixture")
	if not book:
		quit(1)
		return
	raid_reports()
	encounters()
	wardrobe()
	reload_book()
	check(Records.view(book).raids.size()==5 and Records.view(book).victories.size()==Siege.rules.encounters.size(),"cold journal")
	check(Looks.items(book).any(func(item): return item.worn and item.name == "Axe skin"),"cold wardrobe")
	var claimed := {}
	var sets := 0
	var tokens := 0
	var orders := 0
	for level in range(11,51):
		var paid: Array = Levels.by_ordinal(level).exit_conditions().paid
		for group in Events.groups(level):
			sets += 1
			for id in group.pads:
				check(id in paid and id not in claimed,"real unique project "+id)
				claimed[id] = true
			if group.rewards.size()==3: tokens += 1
		for id in paid:
			if "_project_" in id: orders += 1
	check(sets==140 and claimed.size()==840 and tokens==115 and orders==840,"all projects in sets, token cadence")
	for id in Levels.by_ordinal(10).exit_conditions().paid:
		if not book.complete(id): native(id)
	for level in range(11,51):
		run_level(level)
		for group in Events.groups(level):
			check(group.key in book.mission_book().state.claims,group.name+" paid")
		if failed: break
	if not failed:
		var missions = book.mission_book()
		var before: Dictionary = missions.state.duplicate(true)
		for group in Events.groups(50):
			for id in group.pads: book.mission_event("pad",{"id":id})
		check(missions.state == before,"no replay")
		for event in Events.data.firsts:
			Events.first(missions,event)
			check("first/"+event in missions.state.claims,"first "+event)
		for event in ["open_road","regular","frontier","hands_and_belts"]:
			var steps: Array = missions.catalog.ladders[event].steps
			for i in steps.size():
				missions.state.counts[event] = int(steps[i])-1
				Events.progress(book,event)
				check((event+"/"+str(i+1) in missions.state.claims) == (i<4),"held T5 "+event)
		check(missions.state.earned <= 125,"Gem cap")
		reload_book()
	print("CAMPAIGN_RECORDS checks=",checks," failed=",failed)
	quit(int(failed))

func raid_reports() -> void:
	var clock := Clock.new()
	clock.phase = "attack"
	clock.entrance = "gate-east"
	clock.damage(clock.entrance,9)
	for i in 7:
		clock.raids_started = i
		Records.begin(book,clock)
		Records.add(book,"damage",clock.entrance,9)
		Records.add(book,"defeated","wolf")
		Records.add(book,"assists","owl")
		Records.add(book,"crew","Survivor",3)
		Records.finish(book,clock,"Held")
		Records.finish(book,clock,"Held")
	var raids: Array = Records.view(book).raids
	check(raids.size()==5 and raids.front().serial==6 and raids.back().serial==2,"bounded newest first")
	check(raids.front().cost==clock.repair_bill(clock.entrance) and raids.front().crew.Survivor==3,"actual repairs and injuries")

func encounters() -> void:
	var siege := Siege.new()
	check(not siege.begin(9,1) and siege.begin(10,1),"no early boss")
	var original: Dictionary = book.mission_book().state.bank.duplicate(true)
	for i in int(Siege.rules.guard): siege.counter(book,"Dodge")
	check(not siege.won() and siege.move().is_empty(),"loss")
	var level: int = book.settlement.level
	book.settlement.level = 50
	for i in Siege.rules.encounters.size():
		for replay in 2:
			check(siege.begin(50,i),"available")
			for move in Siege.rules.encounters[i][2]:
				check(siege.counter(book,Siege.rules.moves[move][1]),"counter")
			check(siege.won() and not siege.counter(book,"Brace"),"terminal victory")
	book.settlement.level = level
	var state = book.mission_book().state
	check(state.bank == original and state.owned.profile_badge.count("Mark of Honor")==1,"no farmable rewards")

func wardrobe() -> void:
	var shop := Store.empty()
	shop.owned["w1-l4-1"] = true
	shop.gems = 23
	book.world_state[Store.KEY] = shop
	check(not Looks.toggle(book,"pet_fox") and not Looks.toggle(book,"bad"),"no unearned selection")
	check(Looks.toggle(book,"w1-l4-1") and shop.equipped.axe=="w1-l4-1","store slot")
	check(Looks.toggle(book,"profile_badge/0") and shop.gems==23,"earned badge, no spend")
