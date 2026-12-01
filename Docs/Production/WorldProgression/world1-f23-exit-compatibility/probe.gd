extends SceneTree
const Ledger := preload("res://field_inventory.gd")
const Progress := preload("res://field_progression.gd")
const Settlement := preload("res://field_settlement.gd")
const Market := preload("res://field_market.gd")
const Crew := preload("res://field_crew.gd")
var checks := {}
var serial := 0

func check(label: String, ok: bool) -> void:
	checks[label]=ok
	if not ok: push_error(label)

func fresh():
	var book:=Ledger.new()
	book.configure(Progress.offers())
	return book

func stock(book, kind: String, amount: int) -> void:
	for n in amount:
		serial+=1
		assert(book.collect("f23-fixture-"+str(serial),kind))

func pay(book, id: String) -> void:
	var bill: Dictionary = book.remaining(id)
	for kind: String in bill:
		stock(book,kind,int(bill[kind]))
		for n in int(bill[kind]): assert(book.payment(id,kind,false))
	assert(book.complete(id))

func draft_ready(state: Dictionary, required: Array) -> bool:
	return required.all(func(id):return id in state.build_order) and state.settlement.rescued and state.settlement.worker_deliveries>0 and state.settlement.served>0 and state.settlement.processed_wood>0

func _initialize() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=1 or not FileAccess.file_exists(args[0]):
		quit(2)
		return
	var draft:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var level:Dictionary=draft.levels[0]
	var needed:Array=level.exit_requires.paid
	check("fixture consumes the pinned F23 exit shape",needed.size()==9 and level.exit_requires.state==["rescued","worker_deliveries>0","served>0","processed_wood>0"])
	var book=fresh()
	for id: String in needed: pay(book,id)
	var s: Dictionary=book.settlement
	stock(book,"wood",book.survivor_cost+1)
	book.carried.wood-=book.survivor_cost+1
	Crew.fund_survivor(s,book.survivor_cost,book.survivor_cost)
	s.rescued=true
	assert(book.collect("wood-900001","wood"))
	s.worker_receipts=["wood-900001"]
	s.worker_deliveries=1
	s.processed_wood=1
	s.hand_products.planks=1
	stock(book,"meat",1)
	book.carried.meat-=1
	s.cooked=1
	s.counter_stock=1
	s.market.order=Market.new_order(1,1)
	check("fixture contains one balanced native sale",Market.sell(s,1) and s.market.counter_cash==1)
	var proposed:Dictionary=book.snapshot()
	var accepted=fresh()
	check("full native validation accepts this completed draft camp while it remains Level 1",accepted.restore(proposed) and accepted.settlement.level==1 and accepted.settlement.served==1)
	check("draft completion with neither Level 2 building nor owl is satisfied",draft_ready(proposed,needed) and not book.complete("watchtower") and not book.complete("quarry_drill") and not Crew.ever_owned_owl(s))
	check("native Continue predicate still refuses the same completed draft camp",not Settlement.ready_to_continue(s,book.build_order))
	var next:Dictionary=proposed.duplicate(true)
	next.settlement.level=2
	check("changing only the level fails native restore atomically",not accepted.restore(next) and accepted.snapshot()==proposed)
	pay(book,"watchtower")
	pay(book,"quarry_drill")
	stock(book,"stone",1)
	book.carried.stone-=1
	s.processed_stone=1
	s.hand_products.blocks=1
	stock(book,"meat",Crew.OWL_MEAT)
	book.carried.meat-=Crew.OWL_MEAT
	Crew.fund_owl(s,Crew.OWL_MEAT)
	s.owl_hits=1
	check("legacy requirements control unlocks native Continue",Settlement.ready_to_continue(s,book.build_order))
	s.level=2
	check("native loader accepts balanced legacy Level 2 control and retains prior paid items",accepted.restore(book.snapshot()) and accepted.settlement.level==2 and accepted.settlement.served==1 and accepted.complete("watchtower") and accepted.complete("quarry_drill"))
	var no_drill:Array=book.build_order.duplicate()
	no_drill.erase("quarry_drill")
	var s2:Dictionary=s.duplicate(true)
	s2.owl_hits=0
	check("fresh-transition predicate separately requires owl contact and drill",not Settlement.ready_to_continue(s2,book.build_order) and not Settlement.ready_to_continue(s,no_drill))
	print("F23_EXIT ",JSON.stringify({"checks":checks,"native_save_version":book.SAVE_VERSION,"draft_builds":needed,"legacy_control_extra_builds":["watchtower","quarry_drill"],"legacy_control_extra_events":["processed_stone","owl_hits"]}))
	quit(1 if checks.values().has(false) else 0)
