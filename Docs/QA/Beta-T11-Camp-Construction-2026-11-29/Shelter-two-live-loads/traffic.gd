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

const PAIR:=["wood","meat"]

func received_once(j:Dictionary) -> bool:
	for lane:String in PAIR:
		if j.line_load[lane]!=0 or j.hoppers[lane]!=1 or f.inventory.stored[lane]!=0 or f.inventory.carried[lane]!=0:return false
	return not f.persist_blocked

func moving(j:Dictionary) -> bool:
	return PAIR.all(func(lane):return j.line_load[lane]==1 and j.line_progress[lane]>.08 and j.line_progress[lane]<.90 and belt.goods[lane].visible)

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
	var j:Dictionary=inv.settlement
	var disk:String=q._dir.path_join(f.FieldSave.PRIMARY)
	var checkpoint:={}
	if "--reopen" in OS.get_cmdline_user_args():
		checks["cold restored exactly one wood and one raw meat input"] = received_once(j)
	else:
		checks["paid eight-route starting layout empty on both lanes"] = not f.persist_blocked and net.routes.size()==8 and PAIR.all(func(k):return inv.stored[k]==0 and j.hoppers[k]==0 and j.line_load[k]==0)
		var funded:=true
		# Directly issue controlled tokens through native accounting, then
		# let unmodified automatic transport dispatch both lanes.
		for lane:String in PAIR:
			funded = (inv.collect("qa-t11-dual-"+lane,lane) and inv.deposit(lane) and f.settlement_loop.commit_receipt("deposit_"+lane,f.depot.apron.global_position)) and funded
		checks["both source tokens deposited"] = funded
		for i in 240:
			await physics_frame
			if moving(j):break
		checks["both route objects visibly moving at same moment"] = moving(j)
		var objects:={}
		var positions:={}
		var progress:={}
		for lane:String in PAIR:
			objects[lane]=belt.goods[lane]
			positions[lane]=objects[lane].global_position
			progress[lane]=j.line_progress[lane]
		var pin:=FileAccess.get_sha256(disk)
		var previous=net.aisles
		var paths:Dictionary=belt.paths.duplicate(true)
		var routes:Dictionary=net.routes.duplicate(true)
		var rejected=stage_existing_routes(Rect2(-8,-8,16,16))
		checks["intersecting layout rejected with both live loads untouched"] = rejected==null and net.aisles==previous and moving(j) and PAIR.all(func(k):return j.line_progress[k]==progress[k] and objects[k].global_position==positions[k]) and FileAccess.get_sha256(disk)==pin
		var staged=stage_existing_routes(SHELL)
		if staged!=null:
			net.owned_shelter_footprint=SHELL
			net.aisles=staged
			net.route_signature=net._signature(LANES)
			belt.purchase_count=-1
			belt.refresh_paths()
			belt.present()
		checks["unchanged-rail handoff keeps both freight objects and positions"] = staged!=null and staged!=previous and net.aisles==staged and net.routes==routes and belt.paths==paths and moving(j) and FileAccess.get_sha256(disk)==pin and PAIR.all(func(k):return j.line_progress[k]==progress[k] and belt.goods[k]==objects[k] and objects[k].global_position.distance_to(positions[k])<.001)
		for i in 720:
			await physics_frame
			if received_once(j):break
			if j.cooked>0 or f.persist_blocked:break
		var arrivals:Array=f.events.filter(func(e):return e.event=="conveyor_delivery")
		var dispatches:Array=f.events.filter(func(e):return e.event=="conveyor_dispatch")
		checks["both native loads delivered exactly once to distinct destinations"] = received_once(j) and arrivals.size()==2 and dispatches.size()==2 and [arrivals[0].x,arrivals[0].z]!=[arrivals[1].x,arrivals[1].z]
		checkpoint={"progress":progress,"arrivals":arrivals,"dispatches":dispatches,"hoppers":j.hoppers.duplicate(),"cooked":j.cooked}
	print("T11_DUAL ",JSON.stringify({"pid":OS.get_process_id(),"checks":checks,"checkpoint":checkpoint,"sha":FileAccess.get_sha256(disk)}))
	await QA.drain_field_audio(self,f)
	f.queue_free()
	for i in 8:await process_frame
	quit(1 if checks.values().has(false) else 0)
