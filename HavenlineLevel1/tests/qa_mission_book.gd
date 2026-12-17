extends SceneTree
const Book = preload("res://mission_book.gd")
const PanelUI = preload("res://mission_panel.gd")
func _initialize():
	var world := {}
	var b := Book.new(world)
	var d := Book.catalog
	var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/data/w1_level_complete_grants.json"))
	assert(Book.budget(d)==122 and Book.budget(d)<=d.cap and d.cap<=125)
	assert(not b.unlocked())
	for i in range(1,11):
		var rows: Array = source.levels[str(i)].grants
		assert(rows == d.levels[str(i)].grants)
		if i == 10: assert(b.skip_token_balance(5)==4)
		b.confirm(i,rows)
		b.confirm(i,rows)
		assert(b.unlocked()==(i>=5))
	assert(b.state.owned.pet == ["Dog","Owl"])
	# Node 5 and the chest each grant a 30-minute token.
	assert(b.skip_token_balance(5)==4 and b.skip_token_balance(30)==2 and b.gem_balance()==3)
	b.record("raid",5,{"skipped":true,"intact":true})
	assert(b.count("raid")==0)
	for pad in d.sets["2"].pads:
		b.record("pad",2,{"id":pad})
		b.record("pad",2,{"id":pad})
	assert(b.count("pad")==2 and "set/2" in b.state.claims)
	b.clock = func(): return 0
	for i in 2:
		b.record("raid",5,{"intact":true,"standing":["center_hearth","watchtower"]})
		b.record("order",5,{"standing":["center_hearth","watchtower"]})
		b.record("craft",5,{"standing":["center_hearth","watchtower"]})
	assert(b.skip_token_balance(5)==4+1)
	assert("node/10" in b.state.claims)
	var node_gems := Book.gem_sum(d.nodes[9].rewards)
	assert(b.state.weeks==1 and b.gem_balance()-node_gems==5)
	b.clock = func(): return 604800
	assert(b.week()+"cache" not in b.state.claims and b.count("raid")==2)
	for i in 600: b.record("order",5)
	assert("order/5" in b.state.claims and b.gem_balance()-node_gems==7)
	var cold := Book.new(JSON.parse_string(JSON.stringify(world)))
	var before := cold.balance("renown")
	cold.confirm(10,source.levels["10"].grants)
	cold.record("raid",5)
	assert(cold.balance("renown")==before and cold.gem_balance()-node_gems==7)
	assert(not cold.grant_reward("test",{"kind":"gems","qty":118},"a"))
	assert(cold.grant_reward("test",{"kind":"gems","qty":118-node_gems},"a"))
	assert(cold.state.earned == 125)
	assert(cold.reserve("gems",1,"b"))
	assert(not cold.grant_reward("test",{"kind":"gems","qty":1},"c"))
	assert(not cold.grant_reward("test",{"kind":"cash","qty":1},"d"))
	assert(Book.new(world,"other").gem_balance()==0)
	var legacy := Book.new({},"local",6)
	legacy.confirm(5,d.levels["5"].grants)
	assert(legacy.state.claims.is_empty() and not legacy.unlocked())
	var held := {"pending_level_rewards":{"5":{"exit_receipt_hash":"test"}}}
	var resumed := Book.new(held,"local",6)
	resumed.confirm(5,d.levels["5"].grants)
	assert(resumed.unlocked() and held.pending_level_rewards.is_empty())
	for event in d.firsts:
		var first := Book.new({})
		var paid: Array = []
		first.mission_completed.connect(func(key): paid.append(key))
		first.record(event,10)
		var n := first.balance("renown")
		first.record(event,10)
		# A second survivor legitimately earns Full Crew tier two.
		var tier_bonus := 10 if event == "crew" else 0
		assert(first.balance("renown")==n+tier_bonus)
		assert(paid.count("first/"+event)==1 and "first/"+event in first.state.claims)
	for event in d.ladders:
		var track := Book.new({})
		var ladder: Dictionary = d.ladders[event]
		if ladder.name in d.reserved_ladders:
			track.record(event,50)
			assert(track.count(event)==0 and track.state.claims.is_empty())
			continue
		for i in int(ladder.steps.back())+1:
			if event in ["raid","intact"]: track.clock = func(): return 86400*i
			track.record(event,10,{"id":str(i)})
		for i in d.tiers.size(): assert(event+"/"+str(i+1) in track.state.claims)
	var locked := Book.new({})
	locked.record("pet_assist",2)
	locked.record("order",6,{"paid":true})
	assert(locked.state.claims.is_empty())
	locked.record("pet_assist",3)
	assert(locked.count("pet_assist")==1)
	print("MISSION PASS ",Book.budget(d))
	quit()
