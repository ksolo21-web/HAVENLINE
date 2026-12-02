extends "res://tests/qa_t11_basic_placement.gd"

func probe(limit:int, stock:int) -> Dictionary:
	var counter=field.counter
	var belts=field.settlement_loop.conveyors
	var feed=belts.network.counter_feed
	if not feed:
		verify("serving feed exists for size %s"%limit,false)
		return {}
	var trace:={}
	for i in 1800:
		feed.step(1,stock,1./60.,belts.SPEED,true)
		counter.show_goods(field.inventory.settlement)
		if not trace.has("seconds_to_limit") and feed.ready(1,limit):trace["seconds_to_limit"]=float(i+1)/60.
	trace.merge({"receiver":feed.receiver!=null,"storage_slots":belts.buffer_capacity(),"input_stock":stock,"staged_ids":feed.runs.keys(),"limit_ready":feed.ready(1,limit),"one_more_ready":feed.ready(1,limit+1)})
	verify("positive: native feed can stage %s pieces"%limit,trace.limit_ready and feed.runs.size()==limit)
	verify("negative: funded request for %s cannot stage past cap"%(limit+1),stock>=limit+1 and not trace.one_more_ready and not feed.runs.has(1+limit))
	return trace

func writer(_profile:String) -> void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	var j:Dictionary=field.inventory.settlement
	var belts=field.settlement_loop.conveyors
	verify("paid native counter and eight-slot receiver use real tracks",not field.persist_blocked and field.counter.active and belts.buffer_capacity()==8 and j.market.sold.meal==1)
	# Stage an available-stock fixture only for the feed; do not invoke payment or save it.
	j.counter_stock=8
	var wide:=probe(4,8)
	j.counter_stock=0
	verify("move paid counter to constrained bay",field.camp_layout.relocate("north_counter", Vector2(-2.,-9.)))
	belts.refresh_paths()
	verify("counter bay fallback keeps serving feed and loses wide receiver",belts.buffer_capacity()==2 and belts.network.counter_feed!=null and belts.network.receiver==null)
	j.counter_stock=3
	var narrow:=probe(2,3)
	verify("no orders, payments, or debit occurred during staging",j.served==1 and j.market.earned==1 and j.counter_stock==3)
	report={"wide":wide,"narrow":narrow}
