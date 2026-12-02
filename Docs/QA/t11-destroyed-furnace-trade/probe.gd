extends "res://tests/qa_t11_basic_placement.gd"

func is_broken()->bool:
	return "--broken" in OS.get_cmdline_user_args()

func writer(_profile:String)->void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER]:open_site(id)
	var raid=field.encounters.raids
	if is_broken():
		raid.clock.advance(raid.clock.FIRST_WARNING_AFTER,true,true,func():return "gate-east")
		raid.clock.begin_attack()
		verify("raid service destroys the furnace",raid.damage_site("furnace",raid.clock.hp("furnace")) and not field.field_env.hearth_fire.fired)
		raid.clock.end_attack(false,2800.)
	else:
		verify("paid furnace control is lit",field.field_env.hearth_fire.fired)
	field.flush_saves()
	verify("initial damaged or lit checkpoint is durable",not field.persist_blocked and raid.clock.is_down("furnace")==is_broken() and field.camp_active)
	var j:Dictionary=field.inventory.settlement
	supply("meat",1)
	field.inventory.carried.meat-=1
	j.cooked=1
	j.counter_stock=1
	field._persist_world()
	field.flush_saves()
	verify("one staged meal with no earnings before counter advances",not field.persist_blocked and j.market.earned==0 and j.counter_stock==1)
	var counter=field.counter
	for i in 1500:
		field.settlement_loop.advance(1./60.)
		if j.served==1 and counter.sale_order==0:break
		if i%60==0:await process_frame
	verify("real customer orders and pays after the furnace state is set",j.served==1 and j.market.earned==1 and field.inventory.till_balance()==1 and j.counter_stock==0)
	var ex=field.settlement_loop.exchange
	var at:Vector3=counter.service_point.global_position
	field.actor.global_position=Vector3(at.x,0,at.z)
	verify("ordinary counter collection succeeds",ex.visit_counter(false,field.actor.global_position) and field.inventory.till_balance()==0 and j.pocket_cash==1)
	for i in 75:ex.advance(1./60.)
	field.actor.global_position=field.depot.apron.global_position
	verify("warehouse loading area remains available",ex.at_loading_area())
	ex.visit(1./60.,"pad:"+field.carry.STOCK)
	field._checkpoint_lifecycle()
	field.flush_saves()
	verify("banking charges no repair and preserves furnace state",not field.persist_blocked and j.pocket_cash==0 and j.house_cash==1 and raid.clock.is_down("furnace")==is_broken() and raid.clock.spend.is_empty())
	report={"broken":is_broken(),"furnace_lit":field.field_env.hearth_fire.fired,"camp_active":field.camp_active,"served":j.served,"cash_banked":j.house_cash}

func placement_cold(_profile:String)->void:
	var j:Dictionary=field.inventory.settlement
	verify("cold process restores earned money and the same furnace state",not field.persist_blocked and j.house_cash==1 and j.pocket_cash==0 and field.inventory.till_balance()==0 and j.market.earned==1 and j.served==1 and field.field_env.hearth_fire.fired!=is_broken() and field.encounters.raids.clock.is_down("furnace")==is_broken())
