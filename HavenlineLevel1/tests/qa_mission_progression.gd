extends SceneTree
const Inventory = preload("res://field_inventory.gd")
const Settlement = preload("res://field_settlement.gd")
const Book = preload("res://mission_book.gd")

func _initialize() -> void:
	var rules := Book.catalog
	var over := rules.duplicate(true)
	over.weekly.cache[1].qty += 1
	assert(Book.budget(over)>125)
	var book := Inventory.new()
	assert(book.configure(Settlement.Levels.campaign_offers()))
	var original := book.costs.duplicate(true)
	for number in range(1,11):
		var definition := Settlement.Levels.by_ordinal(number)
		var state: Dictionary = Settlement.EMPTY.duplicate(true)
		state.level = number
		state.rescued = true
		state.worker_deliveries = 1
		state.processed_wood = 1
		state.served = maxi(1,definition.customer_demands())
		state.campaign = Settlement.CAMPAIGN.duplicate(true)
		var exit_ids: Array = Settlement.L1_EXIT if number == 1 else definition.exit_conditions().paid.map(definition.purchase_key)
		assert(Settlement.current_exit_met(state,exit_ids))
		assert(book.world_state.is_empty())
		if number > 1:
			var pads: Array = definition.offers().keys().filter(func(id): return "_project_" in id)
			assert(pads == rules.sets[str(number)].pads)
			for pad in pads:
				assert(definition.offers()[pad] == original[pad])
				assert(pad in exit_ids)
	for i in range(2,11):
		book.settlement.level = i
		for pad in rules.sets[str(i)].pads: book.mission_event("pad",{"id":pad})
		assert("set/"+str(i) in book.mission_book().state.claims)
	assert(book.costs == original and book.build_order.is_empty())
	var weekly := Book.new({})
	weekly.confirm(5,rules.levels["5"].grants)
	var ctx := {"standing":["center_hearth","watchtower"],"intact":true}
	for n in range(20):
		var tokens := weekly.skip_token_balance(5)
		var renown := weekly.balance("renown")
		weekly.clock = func(): return 604800*n
		for event in ["raid","craft","order"]: weekly.record(event,6,ctx)
		assert(weekly.week()+"cache" in weekly.state.claims)
		assert(weekly.skip_token_balance(5) >= tokens + 1)
		assert(weekly.balance("renown") >= renown + 45)
		assert(Book.gem_sum(weekly.weekly_cache()) == (2 if n < 17 else 0))
		# The new curve crosses both title nodes during the Gem-paying weeks.
		for node in [10,20]:
			assert((("node/"+str(node)) in weekly.state.claims) == (weekly.balance("renown") >= rules.nodes[node-1].at))
		if n == 16:
			assert("node/10" in weekly.state.claims and "node/20" in weekly.state.claims)
			assert(weekly.gem_balance() - Book.gem_sum(rules.nodes[9].rewards) - Book.gem_sum(rules.nodes[19].rewards)==34)
		var bank: Dictionary = weekly.state.bank.duplicate()
		if n >= 17: weekly.record("craft",6,ctx)
		assert(weekly.state.bank == bank)
	assert(weekly.state.weeks==17)
	assert(weekly.skip_token_balance(5)>=19)
	assert("node/20" in weekly.state.claims)
	assert(weekly.gem_balance() - Book.gem_sum(rules.nodes[9].rewards) - Book.gem_sum(rules.nodes[19].rewards)==34)
	print("MISSION PROGRESSION PASS")
	quit()
