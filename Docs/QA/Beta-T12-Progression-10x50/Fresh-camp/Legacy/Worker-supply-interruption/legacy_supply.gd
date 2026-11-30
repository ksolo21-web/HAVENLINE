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
	if "--interrupt" in args:
		var before:=FileAccess.get_sha256(path)
		var lock:String=q._dir.path_join(f.FieldSave.LOCK)
		var owner:=lock.path_join("owner-"+str(OS.get_process_id()))
		var made_dir:=DirAccess.make_dir_absolute(lock)==OK
		var marker=FileAccess.open(owner,FileAccess.WRITE) if made_dir else null
		checks["real save lock was held before native existing job advanced"] = marker!=null and start.dispatch=="wood" and start.wood_shelf==20
		if marker!=null:
			marker.close()
			for i in 120:
				await physics_frame
				if f.persist_blocked:break
			var failed:=ledger()
			checks["native commit denied and memory rolled back to pending dispatch"] = f.persist_blocked and failed.dispatch=="wood" and failed.wood_shelf==20 and failed.wood_pack==0 and failed.wood_hand==41 and failed.level==2 and failed.cash==1 and failed.order==start.order
			checks["no apparent deposit or debit and durable save bytes unchanged"] = failed.deposits==0 and failed.spends==0 and FileAccess.get_sha256(path)==before
			checks["test lock removed and no staging file slipped through"] = not FileAccess.file_exists(lock.path_join("inventory.stage")) and DirAccess.remove_absolute(owner)==OK and DirAccess.remove_absolute(lock)==OK
		elif made_dir:
			DirAccess.remove_absolute(lock)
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
