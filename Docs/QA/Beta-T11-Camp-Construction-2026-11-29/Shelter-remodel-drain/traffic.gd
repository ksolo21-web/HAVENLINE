extends SceneTree
const QA=preload("res://tests/lifecycle_test_profile.gd")
const Rules=preload("res://field_settlement.gd")
const PAIR:=["wood","meat"]
var f
var belt
var j:Dictionary
var checks:={}
var checkpoint:={}

func _initialize() -> void:call_deferred("run")

func event_count(key:String) -> int:
	return f.events.filter(func(e):return e.event==key).size()

func deposit(tag:String)->bool:
	var funded:=true
	for lane:String in PAIR:
		funded = (f.inventory.collect("qa-drain-"+tag+"-"+lane,lane) and f.inventory.deposit(lane) and f.settlement_loop.commit_receipt("deposit_"+lane,f.depot.apron.global_position)) and funded
	return funded

func tick_until(predicate:Callable,n:int)->bool:
	for i in n:
		await physics_frame
		if predicate.call():return true
	return false

func run() -> void:
	var q=QA.Profile.new()
	if not q.configure(OS.get_cmdline_user_args()) or change_scene_to_file("res://field_opening.tscn")!=OK:
		quit(2)
		return
	await scene_changed
	f=current_scene
	belt=f.settlement_loop.conveyors
	j=f.inventory.settlement
	var net=belt.network
	var sig:String=net.route_signature
	var rails:Dictionary=net.routes.duplicate(true)
	var file:String=q._dir.path_join(f.FieldSave.PRIMARY)
	checks["eight live paid lanes and two source stocks empty"] = not f.persist_blocked and rails.size()==8 and PAIR.all(func(k):return f.inventory.stored[k]==0 and j.line_load[k]==0)
	checks["unknown route signature cannot start hold"] = not belt.begin_remodel_drain("wrong")
	checks["first two freight tokens deposited"] = deposit("first")
	checks["native wood and meat both enter transit"] = await tick_until(func():return PAIR.all(func(k):return j.line_load[k]==1 and j.line_progress[k]>.08),240)
	var progress:Dictionary=j.line_progress.duplicate()
	var pin:=FileAccess.get_sha256(file)
	checks["start uses current signature without writing save or moving cargo"] = belt.begin_remodel_drain(sig) and FileAccess.get_sha256(file)==pin and progress==j.line_progress
	var left:float=belt.remodel_hold_left
	checks["repeated start cannot extend or replace hold"] = not belt.begin_remodel_drain(sig) and belt.remodel_hold_left==left
	checks["two additional freight tokens can be deposited during hold"] = deposit("next")
	var ready:=await tick_until(func():return belt.remodel_hold_status=="ready_to_recheck",215)
	checks["existing loads drain naturally while new ones remain at warehouse"] = ready and event_count("conveyor_delivery")==2 and event_count("conveyor_dispatch")==2 and PAIR.all(func(k):return j.line_load[k]==0 and f.inventory.stored[k]==1)
	checkpoint["drain_elapsed"]=belt.REMODEL_HOLD_SECONDS-belt.remodel_hold_left
	checks["drained condition does not touch rails or mount anything"] = net.routes==rails and net.route_signature==sig and net.owned_shelter_footprint==Rect2()
	f.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	checks["native focus interruption immediately cancels hold"] = belt.remodel_hold_status=="input_interrupted" and belt.remodel_hold_left==0.0
	checks["after focus interruption new loads dispatch without second debit"] = await tick_until(func():return event_count("conveyor_dispatch")==4 and PAIR.all(func(k):return j.line_load[k]==1 and f.inventory.stored[k]==0),150)
	# Controlled receiver-backlog test: freeze the rest of settlement tick so the
	# production benches cannot consume the filled hoppers while we isolate
	# native conveyor advancement and arrival rejection.
	f.set_physics_process(false)
	var before_capacity:Dictionary=j.hoppers.duplicate()
	for k:String in PAIR:j.hoppers[k]=Rules.HOPPER_CAPACITY
	checks["second hold can start for a new request"] = belt.begin_remodel_drain(sig)
	for i in 210:belt.advance(1./60.)
	checks["full receivers keep both loads queued at end without skipping delivery"] = belt.remodel_hold_status=="waiting_for_freight" and PAIR.all(func(k):return j.line_progress[k]==1. and j.line_load[k]==1 and j.hoppers[k]==Rules.HOPPER_CAPACITY) and event_count("conveyor_delivery")==2
	for i in 42:belt.advance(1./60.)
	checks["backlog reaches timeout without deleting cargo or swapping routes"] = belt.remodel_hold_status=="timed_out" and belt.remodel_hold_left==0. and net.routes==rails and PAIR.all(func(k):return j.line_load[k]==1) and event_count("conveyor_delivery")==2
	checks["retry accepts unchanged expected signature"] = belt.begin_remodel_drain(sig)
	belt.release_remodel_drain()
	checks["explicit cancel clears hold without forcing a delivery"] = belt.remodel_hold_status=="cancelled" and belt.remodel_hold_left==0. and event_count("conveyor_delivery")==2
	checks["can arm again after cancel"] = belt.begin_remodel_drain(sig)
	net.route_signature="qa-stale-signature"
	belt.advance(0.)
	checks["signature drift cancels stale hold"] = belt.remodel_hold_status=="invalidated" and belt.remodel_hold_left==0.
	net.route_signature=sig
	for k:String in PAIR:j.hoppers[k]=before_capacity[k]
	belt.advance(1./60.)
	checks["after capacity clears both retained loads arrive once"] = event_count("conveyor_dispatch")==4 and event_count("conveyor_delivery")==4 and PAIR.all(func(k):return j.line_load[k]==0 and j.hoppers[k]==before_capacity[k]+1 and f.inventory.stored[k]==0) and not f.persist_blocked
	checkpoint["final"]={"dispatch":event_count("conveyor_dispatch"),"delivery":event_count("conveyor_delivery"),"load":j.line_load,"progress":j.line_progress,"hoppers":j.hoppers,"on_shelf":f.inventory.stored,"blocked":f.persist_blocked,"error":f.persist_error,"events":f.events.filter(func(e):return e.event in ["conveyor_dispatch","conveyor_delivery"])}
	print("T11_REMODEL_DRAIN ",JSON.stringify({"checks":checks,"checkpoint":checkpoint,"routes":rails.size(),"simulation_hz":60,"pid":OS.get_process_id()}))
	await QA.drain_field_audio(self,f)
	f.queue_free()
	for i in 8:await process_frame
	quit(1 if checks.values().has(false) else 0)
