extends SceneTree
const QA = preload("res://tests/lifecycle_test_profile.gd")
var f
var checks := {}

func _initialize() -> void: call_deferred("run")

func ledger() -> Dictionary:
	var j:Dictionary=f.inventory.settlement
	return {"wood_shelf":f.inventory.stored.wood,"wood_hand":f.inventory.carried.wood,"wood_pack":j.worker_load.wood,"wood_hopper":j.hoppers.wood,"wood_processed":j.processed_wood,"dispatch":j.worker_supply,"deposits":f.events.filter(func(e):return e.event=="deposit_wood").size(),"spends":f.events.filter(func(e):return e.event=="spend_wood").size(),"cash":j.house_cash,"level":j.level,"order":f.inventory.build_order.duplicate()}

func run() -> void:
	var q=QA.Profile.new()
	if not q.configure(OS.get_cmdline_user_args()) or change_scene_to_file("res://field_opening.tscn")!=OK:
		quit(2)
		return
	await scene_changed
	f=current_scene
	var args:=OS.get_cmdline_user_args()
	var path:String=q._dir.path_join(f.FieldSave.PRIMARY)
	var start:=ledger()
	var marks:=[]
	var last:=""
	var transitions:=0
	checks["legacy preview and all eight prior purchases retained; no free saw"] = not f.persist_blocked and f.inventory.settlement.level==2 and f.inventory.legacy_level2 and start.order.size()==8 and f.inventory.complete("expansion_2") and not f.inventory.is_machine_owned("wood")
	if "--owned-control" in args:
		checks.clear()
		checks["native current profile owns saw, no feeder belt"] = f.inventory.is_machine_owned("wood") and not f.settlement_loop.conveyors.line_live("wood") and not f.persist_blocked
		checks["worker has feedable paid saw and shelf wood"] = f.settlement_loop.available_to_feeder("wood") and f.carry.available_on_shelf("wood")>0
		# Select this exact job through the actual controller without waiting
		# on unrelated hunter/service task priorities. Never edit the ledger.
		f.survivor._load_hopper_stock("wood")
		checks["native dispatch reserves wood and begins the supply route"] = f.inventory.settlement.worker_supply=="wood" and f.inventory.stored.wood<start.wood_shelf and f.survivor.phase=="supply_out"
		var prior_dispatch:=""
		var seen_wood_job:bool=f.inventory.settlement.worker_supply=="wood"
		var took_wood_at_saw:=false
		var prev_spends:int=start.spends
		for i in 900:
			await physics_frame
			var j:Dictionary=f.inventory.settlement
			var dispatch:String=j.worker_supply
			if dispatch!=prior_dispatch:
				if marks.size()<20:marks.append({"tick":i,"dispatch":dispatch,"phase":f.survivor.phase})
				prior_dispatch=dispatch
			if dispatch=="wood":seen_wood_job=true
			var spends:int=f.events.filter(func(e):return e.event=="spend_wood").size()
			if seen_wood_job and spends>prev_spends and int(j.hoppers.wood)>0:
				took_wood_at_saw=true
				break
			prev_spends=spends
		checks["selected job still uses the native movement and unloads into paid saw"] = seen_wood_job and took_wood_at_saw and not f.persist_blocked
	elif "--reopen" in args:
		checks["returned wood and clear dispatch persist through separate process"] = start.wood_shelf==21 and start.wood_hand==41 and start.wood_pack==0 and start.wood_hopper==0 and start.wood_processed==1 and start.cash==1 and start.dispatch==""
		for i in 8:await physics_frame
		checks["no duplicate delivery during immediate cold startup"] = ledger().wood_shelf==21 and ledger().deposits==0
	else:
		checks["seed owns exactly one held legacy wood and starts real porter's supply job"] = start.dispatch=="wood" and start.wood_shelf==20 and start.wood_pack==0 and f.survivor.phase=="supply_out"
		for i in 720:
			await physics_frame
			var phase:String=f.survivor.phase
			if phase!=last:
				transitions+=1
				if marks.size()<10:marks.append({"tick":i,"phase":phase,"position":str(f.survivor.actor.global_position)})
				last=phase
			if f.inventory.settlement.worker_supply=="":
				break
		var end:=ledger()
		checks["old one-unit dispatch acknowledged once in its own shelf"] = end.wood_shelf==start.wood_shelf+1 and end.dispatch=="" and end.deposits==1
		checks["no saw input, no new supply, no debit to the player"] = end.wood_hand==start.wood_hand and end.wood_hopper==start.wood_hopper and end.wood_pack==0 and end.wood_processed==start.wood_processed and end.spends==0 and end.cash==start.cash and end.order==start.order and not f.persist_blocked
	print("T12_LEGACY_SUPPLY ",JSON.stringify({"pid":OS.get_process_id(),"checks":checks,"initial":start,"final":ledger(),"phases":marks,"phase_transition_count":transitions,"disk_sha":FileAccess.get_sha256(path)}))
	await QA.drain_field_audio(self,f)
	f.queue_free()
	for i in 8:await process_frame
	quit(1 if checks.values().has(false) else 0)
