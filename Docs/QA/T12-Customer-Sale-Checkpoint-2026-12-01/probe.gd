extends "res://tests/qa_t11_basic_placement.gd"
const Market=preload("res://field_market.gd")
var trade_cues:=0
var departures:=0

func numbers()->Array:
	var j:Dictionary=field.inventory.settlement
	return [int(j.counter_stock),int(j.market.counter_cash),int(j.market.earned),int(j.served)]

func writer(profile:String)->void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	var counter=field.counter
	if "--retry" not in OS.get_cmdline_user_args():
		for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER]:open_site(id)
		supply("meat",1)
		field.inventory.carried.meat-=1
		var j:Dictionary=field.inventory.settlement
		j.cooked=1
		j.counter_stock=1
		j.market.order=Market.new_order(1,1)
		counter.set_active(true,0)
		field._persist_world()
		field.flush_saves()
	verify("input checkpoint has one meal and zero cash",not field.persist_blocked and numbers()==[1,0,0,0])
	counter.exchange_event.connect(func(id,_at):if id=="counter_trade":trade_cues+=1)
	counter.served.connect(func(_id):departures+=1)
	for i in 360:
		counter.advance(1./60.)
		if counter.sale_order!=0:break
	verify("native customer walked to the desk and staged order one",counter.sale_order==1 and not counter.sale_committed and counter.front_ready(1))
	if counter.sale_order!=1:return
	field._persist_world()
	field.flush_saves()
	var disk:String=profile.path_join(field.FieldSave.PRIMARY)
	var before:=FileAccess.get_sha256(disk)
	var fault:bool="--retry" not in OS.get_cmdline_user_args()
	var lock:String=profile.path_join(field.FieldSave.LOCK)
	var marker:=lock.path_join("owner-%d"%OS.get_process_id())
	if fault:
		verify("real save lock is present before customer pays",DirAccess.make_dir_absolute(lock)==OK)
		var f:=FileAccess.open(marker,FileAccess.WRITE)
		if f==null:
			verify("lock marker",false)
			return
		f.close()
	field.set_physics_process(true)
	field.carry.set_physics_process(true)
	counter._serve(counter.FOOD_TO_BOARD+.01)
	verify("native payment starts transfer before durable acknowledgement",numbers()==[0,1,1,1] and counter.sale_committed and trade_cues==1 and counter.cash_in_exchange()==1 and FileAccess.get_sha256(disk)==before)
	field.flush_saves()
	var after:=FileAccess.get_sha256(disk)
	var observation={"sale_committed_after_save":counter.sale_committed,"cash_in_flight_after_save":counter.cash_in_exchange(),"trade_cue":trade_cues}
	if fault:
		verify("failed save restores meal, cash and identity and keeps checkpoint bytes",field.persist_blocked and numbers()==[1,0,0,0] and after==before)
	else:
		verify("retry payment is charged exactly once and written",not field.persist_blocked and numbers()==[0,1,1,1] and after!=before)
	if fault:
		var elapsed:float=counter.sale_elapsed
		for i in 72:await physics_frame
		verify("native loop freezes the stale sale instead of letting the guest depart",counter.sale_order==1 and counter.sale_elapsed==elapsed and counter.sale_committed and departures==0)
		observation["native_freezes_sale"]=true
	# Diagnostic only for the failed case: drive the component in isolation
	# to see whether its rejected transfer was canceled. Normal play is paused.
	for i in 140:
		if counter.sale_order==0:break
		counter.advance(1./60.)
	observation["departures_after_save"]=departures
	observation["guest_carrying_food"]=not counter.leaving.is_empty() and not counter.leaving[0].food.is_empty()
	verify("finishing presentation does not change either ledger",numbers()==([1,0,0,0] if fault else [0,1,1,1]))
	if fault:
		DirAccess.remove_absolute(marker)
		DirAccess.remove_absolute(lock)
	report={"ledger":numbers(),"fault":fault,"observation":observation,"sha":after}

func placement_cold(profile:String)->void:
	var paid:bool="--final" in OS.get_cmdline_user_args()
	verify("separate process restores one correct sale checkpoint",not field.persist_blocked and numbers()==([0,1,1,1] if paid else [1,0,0,0]))
	verify("counter does not open with a replaying sale animation",field.counter.sale_order==0 and not field.counter.sale_committed)
	report={"ledger":numbers(),"expected_paid":paid,"sha":FileAccess.get_sha256(profile.path_join(field.FieldSave.PRIMARY))}
