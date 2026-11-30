extends SceneTree
const QA=preload("res://tests/lifecycle_test_profile.gd")
const PAIR:=["wood","meat"]
var f
var belt
var j:Dictionary
var checks:={}

func _initialize()->void:call_deferred("run")

func deposit(tag:String)->bool:
	var funded:=true
	for lane:String in PAIR:
		funded=(f.inventory.collect("qa-hold-reopen-"+tag+"-"+lane,lane) and f.inventory.deposit(lane) and f.settlement_loop.commit_receipt("deposit_"+lane,f.depot.apron.global_position)) and funded
	return funded

func counts(event:String, is_delivery:bool)->Dictionary:
	var result:={"wood":0,"meat":0}
	for k:String in PAIR:
		var p:Vector3=belt.paths[k][-1 if is_delivery else 0]
		result[k]=f.events.filter(func(e):return e.event==event and Vector2(e.x,e.z).distance_to(Vector2(p.x,p.z))<.002).size()
	return result

func moving()->bool:
	return PAIR.all(func(k):return j.line_load[k]==1 and j.line_progress[k]>.08 and j.line_progress[k]<.90 and belt.goods[k].visible)

func snapshot()->Dictionary:
	var result:={}
	for k:String in PAIR:
		var p:Vector3=belt.goods[k].global_position
		result[k]={"progress":j.line_progress[k],"xyz":[p.x,p.y,p.z],"shelf":f.inventory.stored[k],"load":j.line_load[k]}
	return result

func write_proof(path:String,result:Dictionary)->void:
	var out:=FileAccess.open(path,FileAccess.WRITE)
	out.store_string(JSON.stringify(result))
	out.close()

func run()->void:
	var q=QA.Profile.new()
	if not q.configure(OS.get_cmdline_user_args()) or change_scene_to_file("res://field_opening.tscn")!=OK:
		quit(2)
		return
	await scene_changed
	f=current_scene
	belt=f.settlement_loop.conveyors
	j=f.inventory.settlement
	var disk:String=q._dir.path_join(f.FieldSave.PRIMARY)
	var proof:String=q._dir.path_join("freight-proof.json")
	var phase:="writer"
	var metrics:={}
	if "--reopen" in OS.get_cmdline_user_args():
		phase="reopen"
		var prior:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(proof))
		belt.present()
		var recovered:=snapshot()
		checks["fresh process read exact pause bytes"] = FileAccess.get_sha256(disk)==prior.sha and not f.persist_blocked
		checks["no stale dispatch hold and no pending shelter claimed"] = belt.remodel_hold_left==0. and belt.remodel_hold_status=="idle" and belt.network.owned_shelter_footprint==Rect2()
		checks["same two visible cargo positions, cursors and queued shelf tokens"] = moving() and PAIR.all(func(k):
			var a:Array=recovered[k].xyz
			var b:Array=prior.freight[k].xyz
			return Vector3(a[0],a[1],a[2]).distance_to(Vector3(b[0],b[1],b[2]))<.001 and absf(recovered[k].progress-prior.freight[k].progress)<.000001 and int(recovered[k].shelf)==1)
		var first_delivered:={}
		for i in 720:
			await physics_frame
			var arrivals:=counts("conveyor_delivery",true)
			var starts:=counts("conveyor_dispatch",false)
			for k:String in PAIR:
				if not first_delivered.has(k) and arrivals[k]>0:
					first_delivered[k]=starts[k]
			if arrivals=={"wood":2,"meat":2} or f.persist_blocked:break
		checks["original loads both landed before the next same-lane dispatch"] = first_delivered=={"wood":0,"meat":0}
		checks["only the queued stock dispatched, then all four pieces arrived"] = counts("conveyor_dispatch",false)=={"wood":1,"meat":1} and counts("conveyor_delivery",true)=={"wood":2,"meat":2} and PAIR.all(func(k):return f.inventory.stored[k]==0 and j.line_load[k]==0) and not f.persist_blocked
		for i in 125:await physics_frame
		checks["no repeat on either raw lane"] = counts("conveyor_delivery",true)=={"wood":2,"meat":2} and counts("conveyor_dispatch",false)=={"wood":1,"meat":1}
		metrics={"read_sha":prior.sha,"restored":recovered,"first_delivery_dispatch_count":first_delivered,"arrived":counts("conveyor_delivery",true),"dispatched":counts("conveyor_dispatch",false)}
	else:
		checks["starting profile has eight lanes and empty inputs"] = belt.network.routes.size()==8 and PAIR.all(func(k):return j.line_load[k]==0 and f.inventory.stored[k]==0) and not f.persist_blocked
		checks["first tags deposited normally"] = deposit("moving")
		for i in 240:
			await physics_frame
			if moving():break
		checks["both native cargo paths moving"] = moving()
		checks["hold active against current route signature"] = belt.begin_remodel_drain(belt.network.route_signature) and belt.remodel_hold_left>0.
		checks["new tokens remain queued on shelves during hold"] = deposit("queued") and PAIR.all(func(k):return f.inventory.stored[k]==1) and counts("conveyor_dispatch",false)=={"wood":1,"meat":1}
		for i in 9:await physics_frame
		var previous:=snapshot()
		var pin:=FileAccess.get_sha256(disk)
		var original_routes:Dictionary=belt.network.routes.duplicate(true)
		checks["still waiting with active moving load"] = moving() and belt.remodel_hold_status=="waiting_for_freight"
		f.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
		f.set_physics_process(false)
		var saved:=FileAccess.get_sha256(disk)
		var envelope:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(disk))
		var state:Dictionary=JSON.parse_string(envelope.payload)
		checks["native pause cancels hold without moving cargo or changing rails"] = belt.remodel_hold_left==0. and belt.remodel_hold_status=="input_interrupted" and belt.network.routes==original_routes and snapshot()==previous
		checks["native pause stored both cursors, both loads, and queued shelf counts"] = saved!=pin and not f.persist_blocked and PAIR.all(func(k):
			return state.stored[k]==1 and state.settlement.line_load[k]==1 and absf(state.settlement.line_progress[k]-previous[k].progress)<.000001)
		checks["hold is not saved and no early delivery occurred"] = not envelope.payload.contains("remodel_hold") and counts("conveyor_delivery",true)=={"wood":0,"meat":0}
		metrics={"sha":saved,"freight":previous}
		write_proof(proof,metrics)
	print("T11_DRAIN_REOPEN ",JSON.stringify({"stage":phase,"checks":checks,"metrics":metrics,"pid":OS.get_process_id(),"final_sha":FileAccess.get_sha256(disk)}))
	await QA.drain_field_audio(self,f)
	f.queue_free()
	for i in 8:await process_frame
	quit(1 if checks.values().has(false) else 0)
