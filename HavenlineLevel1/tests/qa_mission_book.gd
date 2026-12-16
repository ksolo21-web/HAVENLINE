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
		b.confirm(i,rows,false)
		b.confirm(i,rows,true)
		assert(b.unlocked()==(i>=5))
	assert(b.state.owned.pet == ["Dog","Owl"])
	assert(b.skip_token_balance(5)==4+1 and b.skip_token_balance(30)==1 and b.gem_balance()==3)
	b.record("raid",5,{"skipped":true,"intact":true})
	assert(b.count("raid")==0)
	for pad in d.sets["2"].pads:
		b.record("pad",2,{"id":pad})
		b.record("pad",2,{"id":pad})
	assert(b.count("pad")==2 and "set/2" in b.state.claims)
	b.clock = func(): return 0
	for i in 2:
		b.record("raid",5,{"intact":true})
		b.record("order",5,{"standing":["center_hearth"]})
		b.record("craft",5,{"standing":["watchtower"]})
	assert(b.state.weeks==1 and b.gem_balance()==5)
	b.clock = func(): return 604800
	assert(b.week()+"cache" not in b.state.claims and b.count("raid")==2)
	for i in 600: b.record("order",5)
	assert("order/5" in b.state.claims and b.gem_balance()==7)
	var cold := Book.new(JSON.parse_string(JSON.stringify(world)))
	var before := cold.balance("renown")
	cold.confirm(10,source.levels["10"].grants,false)
	cold.record("raid",5)
	assert(cold.balance("renown")==before and cold.gem_balance()==7)
	assert(cold.grant_reward("test",{"kind":"gems","qty":118},"a"))
	assert(cold.reserve("gems",1,"b"))
	assert(not cold.grant_reward("test",{"kind":"gems","qty":1},"c"))
	assert(not cold.grant_reward("test",{"kind":"cash","qty":1},"d"))
	assert(Book.new(world,"other").gem_balance()==0)
	print("MISSION PASS ",Book.budget(d))
	quit()
