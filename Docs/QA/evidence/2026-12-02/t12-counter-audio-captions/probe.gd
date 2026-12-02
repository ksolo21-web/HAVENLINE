extends "res://tests/qa_t11_basic_placement.gd"

func writer(_profile:String)->void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER]:open_site(id)
	var muted:bool="--muted" in OS.get_cmdline_user_args()
	field.sound.set_muted(muted,false)
	field.access.values.captions=true
	field.opening_hud.hide_event_caption()
	# Exercise the independent caption/audio routing with a known caption
	# to prevent a missing HUD configuration masquerading as a gap.
	field._event("purchase",field.actor.global_position)
	verify("captions work independently of mute",caption()=="Purchase complete")
	field.opening_hud.hide_event_caption()
	supply("meat",1)
	field.inventory.carried.meat-=1
	var j:Dictionary=field.inventory.settlement
	j.cooked=1
	j.counter_stock=1
	var counter=field.counter
	counter.set_active(true,0)
	field._persist_world()
	field.flush_saves()
	var started:Array=[]
	field.sound.cue_started.connect(func(name,_seconds,_slot):started.append(name))
	var captions:={}
	for i in 1200:
		field.sound._process(1./60.)
		counter.advance(1./60.)
		if j.served==1 and not captions.has("sold"):
			captions["sold"]=caption()
			verify("actual market sale posts once before pickup",count_event("meal_served")==1 and field.inventory.till_balance()==1 and j.pocket_cash==0 and j.house_cash==0)
		if j.served==1 and counter.sale_order==0:break
	verify("one cooked meal was paid and physically left by a customer",j.served==1 and j.counter_stock==0 and counter.sale_order==0 and counter.cash_in_exchange()==0 and field.inventory.till_balance()==1)
	var ex=field.settlement_loop.exchange
	field.actor.global_position=counter.to_global(Vector3(0,0,1.12))
	verify("real counter pickup moves the coin to the player's hand",ex.visit_counter(false,field.actor.global_position) and field.inventory.till_balance()==0 and j.pocket_cash==1 and count_event("counter_pickup")==1)
	captions["picked_up"]=caption()
	for i in 75:
		field.sound._process(1./60.)
		ex.advance(1./60.)
	field.actor.global_position=field.depot.apron.global_position
	verify("owned loading area eligible for bank deposit",ex.at_loading_area() and field.depot.target_at(field.actor.global_position)==field.carry.STOCK)
	ex.visit(1./60.,"pad:"+field.carry.STOCK)
	verify("native deposit moves one coin to the warehouse",j.pocket_cash==0 and j.house_cash==1 and count_event("goods_stored")==1)
	captions["banked"]=caption()
	for i in 120:ex.advance(1./60.)
	verify("bank still has a separate visible stored receipt",ex.storage_receipt().to_lower().contains("stored"))
	verify("transaction captions absent despite enabled caption control",captions=={"sold":"","picked_up":"","banked":""})
	verify("audio-fired cues match mute and reuse paper for sale and pickup",started.is_empty() if muted else started.count("service_cash_paper")==2 and started.count("deposit_wood")==1)
	field._checkpoint_lifecycle()
	field.flush_saves()
	verify("banked coin saved without an extra sale",not field.persist_blocked and j.market.earned==1)
	report={"muted":muted,"captions":captions,"cue_starts":started,"visible_receipt":ex.storage_receipt()}

func placement_cold(_profile:String)->void:
	var j:Dictionary=field.inventory.settlement
	verify("cold boot retains one earned banked coin and no new transaction event",not field.persist_blocked and j.market.earned==1 and j.house_cash==1 and j.pocket_cash==0 and field.inventory.till_balance()==0 and count_event("meal_served")==0)

func count_event(id:String)->int:
	return field.events.filter(func(e):return e.event==id).size()

func caption()->String:
	var c=field.opening_hud.event_caption
	return c.text if is_instance_valid(c) and c.is_visible_in_tree() else ""
