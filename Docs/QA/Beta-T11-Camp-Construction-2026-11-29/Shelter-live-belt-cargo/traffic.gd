extends SceneTree
const QA=preload("res://tests/lifecycle_test_profile.gd")
const SHELL:=Rect2(-4.89,1.055,2.78,2.54)
const LANES:=["wood","stone","meat","planks","blocks","meal","meal_to_store","stored_meal"]
var f
var checks:={}

func _initialize() -> void:call_deferred("run")

func overlap(a:Vector2,b:Vector2,r:Rect2) -> bool:
	if r.has_point(a) or r.has_point(b):return true
	var c:=[r.position,Vector2(r.end.x,r.position.y),r.end,Vector2(r.position.x,r.end.y)]
	for k in 4:
		if Geometry2D.segment_intersects_segment(a,b,c[k],c[(k+1)%4])!=null:return true
	return false

func hits(net,r:Rect2, margin:float) -> Array:
	var out:=[]
	for lane:String in net.routes:
		var route:PackedVector3Array=net.routes[lane]
		for i in range(1,route.size()):
			var a:=route[i-1]
			var b:=route[i]
			if overlap(Vector2(a.x,a.z),Vector2(b.x,b.z),r.grow(margin)):
				out.append(lane)
				break
	return out

const Aisles=preload("res://field_conveyor_aisles.gd")
var net
var belt

func stage_existing_routes(site:Rect2):
	# QA only. We test the unchanged-geometry fast path; changed routes
	# must wait for cargo to drain or use separately verified remapping.
	if not hits(net,site,.20).is_empty():return null
	var a=Aisles.new()
	a.install(f,net.routes,net.gauge,site)
	if a.services != net.aisles.services:return null
	return a

func run() -> void:
	var q=QA.Profile.new()
	if not q.configure(OS.get_cmdline_user_args()) or change_scene_to_file("res://field_opening.tscn")!=OK:
		quit(2)
		return
	await scene_changed
	f=current_scene
	belt=f.settlement_loop.conveyors
	net=belt.network
	var inv=f.inventory
	var disk:String=q._dir.path_join(f.FieldSave.PRIMARY)
	var pid:=OS.get_process_id()
	if "--reopen" in OS.get_cmdline_user_args():
		checks["cold restored one native saw input and no pending packet"] = not f.persist_blocked and inv.settlement.hoppers.wood==1 and inv.settlement.line_load.wood==0 and inv.stored.wood==0
		print("T11_BELT_COLD ",JSON.stringify({"pid":pid,"checks":checks,"sha":FileAccess.get_sha256(disk)}))
	else:
		checks["paid layout routes exist, no starting wood loaded"] = not f.persist_blocked and net.routes.size()==8 and inv.stored.wood==0 and inv.settlement.hoppers.wood==0 and inv.settlement.line_load.wood==0
		# A single controlled source token is issued/deposited through the
		# native ledger, not written to the raw fixture or in-flight state.
		checks["one controlled wood source funds a real automatic dispatch"] = inv.collect("qa-t11-traffic-single-wood","wood") and inv.deposit("wood") and f.settlement_loop.commit_receipt("deposit_wood",f.depot.apron.global_position)
		for i in 240:
			await physics_frame
			if inv.settlement.line_load.wood==1 and inv.settlement.line_progress.wood>=.29:break
		var j:Dictionary=inv.settlement
		var cargo:Node3D=belt.goods.wood
		var pos:=cargo.global_position
		var p:float=j.line_progress.wood
		var prior_aisles=net.aisles
		var prior_routes:Dictionary=net.routes.duplicate(true)
		var prior_paths:Dictionary=belt.paths.duplicate(true)
		var pin:=FileAccess.get_sha256(disk)
		var attempt=stage_existing_routes(Rect2(-8.,-8.,16.,16.))
		checks["denied obstruction never disturbs live cargo or network"] = attempt==null and net.aisles==prior_aisles and net.routes==prior_routes and j.line_load.wood==1 and j.line_progress.wood==p and cargo.global_position==pos and FileAccess.get_sha256(disk)==pin
		var a=stage_existing_routes(SHELL)
		checks["valid changed walking geometry staged without touching freight"] = a!=null and net.aisles==prior_aisles and j.line_load.wood==1 and p>=.29 and p<.38 and cargo.visible
		if a!=null:
			# One synchronous publish; retain existing rail and freight nodes.
			net.owned_shelter_footprint=SHELL
			net.aisles=a
			net.route_signature=net._signature(LANES)
		belt.purchase_count=-1
		belt.refresh_paths()
		belt.present()
		checks["refresh reuses staged aisle and identical physical rail paths"] = a!=null and net.aisles==a and net.routes==prior_routes and belt.paths==prior_paths and belt.goods.wood==cargo
		checks["the visible object does not jump and the packet progress is identical"] = cargo.global_position.distance_to(pos)<.001 and j.line_progress.wood==p and j.line_load.wood==1 and j.hoppers.wood==0 and inv.stored.wood==0 and FileAccess.get_sha256(disk)==pin
		var first_progress:=p
		for i in 720:
			await physics_frame
			if j.line_load.wood==0 and j.hoppers.wood==1:break
			first_progress=maxf(first_progress,float(j.line_progress.wood))
		var arrivals:Array=f.events.filter(func(e):return e.event=="conveyor_delivery")
		var dispatches:Array=f.events.filter(func(e):return e.event=="conveyor_dispatch")
		checks["native transport resumed and delivered the same single wood once"] = first_progress>p and j.line_load.wood==0 and j.hoppers.wood==1 and inv.stored.wood==0 and inv.carried.wood==0 and arrivals.size()==1 and dispatches.size()==1 and not f.persist_blocked
		print("T11_BELT_TRAFFIC ",JSON.stringify({"pid":pid,"checks":checks,"progress_at_handoff":p,"max_progress_before_delivery":first_progress,"pos":str(pos),"arrival":arrivals,"dispatch":dispatches,"sha":FileAccess.get_sha256(disk)}))
	await QA.drain_field_audio(self,f)
	f.queue_free()
	for i in 8:await process_frame
	quit(1 if checks.values().has(false) else 0)
