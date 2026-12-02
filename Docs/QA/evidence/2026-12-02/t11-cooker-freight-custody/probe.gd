extends "res://tests/qa_t11_basic_placement.gd"
const SITE:="cooker"
const Journal=preload("res://field_settlement.gd")

func writer(profile:String)->void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	var loop=field.settlement_loop
	var j:Dictionary=field.inventory.settlement
	var belts=loop.conveyors
	belts.refresh_paths()
	verify("paid camp fixture has all freight routes and a reserved raw parcel",not field.persist_blocked and belts.network.routes.size()==8 and j.line_load.meat==1 and j.hoppers.meat==0)
	var control:bool="--warehouse" in OS.get_cmdline_user_args()
	var finished:bool="--finished" in OS.get_cmdline_user_args()
	var mode:="warehouse" if control else ("finished" if finished else "raw")
	if finished or control:
		for i in 1200:
			belts.advance(1./60.)
			if j.hoppers.meat==1:break
		verify("native raw lane delivered one meat to working cooker",j.hoppers.meat==1)
		for i in 150:
			loop._advance_production(1./60.)
			if j.cooked==2:break
		verify("native cycle finished one new meal, still at cooker",j.cooked==2 and Journal.waiting_meals(j)==1 and j.counter_stock==0)
		field.actor.global_position=field.lakeshore.output_apron_position()
		verify("intact cooker output apron is reachable",field.lakeshore.at_output(field.actor.global_position))
	if control:
		# Hold the counter closed briefly so native dispatch chooses warehouse.
		field.counter.set_active(false,j.served)
		for i in 1200:
			belts.advance(1./60.)
			if j.product_store.meal==1:break
		verify("control has one real completed meal on the warehouse shelf before destruction",j.product_store.meal==1 and j.counter_stock==0 and Journal.waiting_meals(j)==0)
		field.counter.set_active(true,j.served)
	var raid=field.encounters.raids
	raid.clock.advance(raid.clock.FIRST_WARNING_AFTER,true,true,func():return "gate-east")
	raid.clock.begin_attack()
	verify("cooker destroyed by native raid damage",raid.damage_site(SITE,raid.clock.hp(SITE)) and raid.clock.is_down(SITE) and not field.lakeshore.available)
	raid.clock.end_attack(false,2800.)
	if finished:
		verify("same apron now rejects pickup without spending the existing meal",not loop.collect_meal() and Journal.waiting_meals(j)==1)
		field.actor.global_position=Vector3(1.72,0.,1.8)
		for i in 1500:
			loop.advance_unattended(1./60.)
			if j.counter_stock==1:break
		verify("outgoing belt delivers the very same finished meal despite wreck",j.cooked==2 and j.counter_stock==1 and Journal.waiting_meals(j)==0 and j.product_store.meal==0 and j.line_load.meal==0)
	elif control:
		for i in 1500:
			loop.advance_unattended(1./60.)
			if j.counter_stock==1:break
		verify("warehouse lane remains functional after cooker loss and delivers once",j.cooked==2 and j.counter_stock==1 and j.product_store.meal==0 and j.line_load.stored_meal==0)
	else:
		var old_stock:int=field.inventory.stored.meat
		var old_progress:float=j.line_progress.meat
		verify("first raw piece was still in transit at the moment of destruction",old_progress<1. and j.line_load.meat==1)
		for i in 1500:loop.advance_unattended(1./60.)
		verify("raw lane reaches the end and holds the original piece while wrecked",j.line_load.meat==1 and j.line_progress.meat==1. and j.hoppers.meat==0 and j.cooked==1 and field.inventory.stored.meat==old_stock)
	field._checkpoint_lifecycle()
	field.flush_saves()
	verify("native custody state checkpointed",not field.persist_blocked)
	report=reading(j,mode)
	var f:=FileAccess.open(profile.path_join("wreck-custody.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(report))
	f.close()

func placement_cold(profile:String)->void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	var before:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(profile.path_join("wreck-custody.json")))
	var j:Dictionary=field.inventory.settlement
	verify("cold engine restores the destroyed cooker and exact parcel type and amounts",not field.persist_blocked and field.encounters.raids.clock.is_down(SITE) and not field.lakeshore.available and same_reading(reading(j,before.mode),before))
	for i in 360:field.settlement_loop.advance_unattended(1./60.)
	report=reading(j,before.mode)
	verify("cold freight advance cannot duplicate the meal or silently consume the raw parcel",same_reading(report,before))

func reading(j:Dictionary,mode:String)->Dictionary:
	return {"mode":mode,"cooked":j.cooked,"served":j.served,"waiting":Journal.waiting_meals(j),"counter":j.counter_stock,"warehouse":j.product_store.meal,"raw_shelf":field.inventory.stored.meat,"raw_hopper":j.hoppers.meat,"raw_on_belt":j.line_load.meat,"raw_progress":j.line_progress.meat}

func same_reading(a:Dictionary,b:Dictionary)->bool:
	return a.keys().all(func(k):return a[k]==b[k])
