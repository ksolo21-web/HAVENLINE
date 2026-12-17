extends SceneTree
const Book = preload("res://mission_book.gd")

func _initialize() -> void:
	var rules := Book.catalog
	var track := Book.new({})
	track.record("login",1)
	assert(track.balance("renown") == 0)
	for i in rules.nodes.size():
		var node: Dictionary = rules.nodes[i]
		var key := "node/" + str(i+1)
		var delta := int(node.at) - track.balance("renown")
		assert(track.grant_reward("test",track.renown(delta-1),key+"/before"))
		assert(key not in track.state.claims)
		assert(track.grant_reward("test",track.renown(1),key))
		assert(key in track.state.claims)
		assert(not track.grant_reward("test",track.renown(1),key))
		for item in node.rewards:
			if item.kind not in ["skip_token","gems"]:
				assert(item.label in track.state.owned[item.kind])
		assert(track.gem_balance() == 5 * floori((i+1)/10.0))
	assert(track.balance("renown") == 1700)
	assert(track.owned_titles() == ["Warm Hands","Steady Flame","Beacon Keeper"])
	assert(track.state.owned.decor.count("Camp pennant") == 4)
	assert(track.owned_cosmetics().count("Profile sticker") == 4)
	assert(track.skip_token_balance(30) == 4 and track.skip_token_balance(5) == 0)

	var reserved := 0
	for event in rules.ladders:
		var ladder: Dictionary = rules.ladders[event]
		var book := Book.new({})
		book.record(event,int(ladder.min_level)-1,{"id":"early"})
		assert(book.count(event) == 0)
		for i in 5:
			var rows := Book.tier_rows(ladder,i)
			assert(rows.back().qty == [5,10,15,20,30][i])
			assert(Book.gem_sum(rows) == (2 if i==4 else 0))
			if i == 4:
				assert(rows[0].label == ladder.title and rows[1].label == ladder.cosmetic)
		if ladder.name in rules.reserved_ladders:
			reserved += 1
			book.state.counts[event] = int(ladder.steps.back())-1
			book.record(event,50)
			assert(book.state.claims.is_empty() and book.gem_balance() == 0)
	assert(reserved == 4 and rules.ladders.size() == 14)

	var mill := Book.new({},"local",19)
	for id in ["woodshed_step1","woodshed","woodshed_2","woodshed_2"]:
		mill.record("pad",19,{"id":id})
	assert(mill.count("upgrade") == 2 and mill.count("field_guide") == 2)
	assert("woodshed" in mill.state.pads and "saw_mk2" in mill.state.discoveries)
	var world := {}
	var fights := Book.new(world)
	fights.clock = func(): return 86400
	for i in 8: fights.record("raid",2,{"intact":true})
	assert(fights.count("raid") == 6 and fights.count("intact") == 6)
	var cold := Book.new(JSON.parse_string(JSON.stringify(world)))
	cold.clock = func(): return 86400
	cold.record("raid",2,{"intact":true})
	assert(cold.count("raid") == 6 and cold.count("intact") == 6)
	cold.clock = func(): return 172800
	cold.record("raid",2,{"intact":true})
	assert(cold.count("raid") == 7 and cold.count("intact") == 7)
	print("MISSION COMPASS PASS")
	quit()
