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

const Network=preload("res://field_conveyor_network.gd")
const Gauge=preload("res://field_conveyor_gauge.gd")

func detached_reroute() -> Dictionary:
	# No rebuild() here: it changes live storehouse fittings and deletes rail nodes.
	var preview=Network.new()
	preview.install(f)
	preview.receiver=net.receiver
	preview.receive_from_east=net.receive_from_east
	var court:Rect2=f.camp_layout.bounds().grow(-.245)
	var result:={}
	for center:Vector2 in [Vector2(-5.156,-5.0),Vector2(-5.156,-5.7),Vector2(-5.156,-2.2),Vector2(-8.68,-3.25)]:
		# Deliberately small QA obstruction, not a sellable shelter footprint.
		var site:=Rect2(center-Vector2(.09,.09),Vector2(.18,.18))
		preview.owned_shelter_footprint=site
		var boxes:Array[Rect2]=preview._boxes()
		if preview.receiver:boxes.append(preview.receiver.shell.grow(preview.Planner.PAD))
		for order:Array in [["blocks","meal","meal_to_store","meat","planks","stone","stored_meal","wood"], Network.ORDER]:
			var planned:Array=preview._plan(LANES,order,boxes,court)
			var proposed:Dictionary=planned[0]
			if proposed.size()!=LANES.size():continue
			for lane in ["meal","stored_meal"]:
				if preview.receiver:
					var path:PackedVector3Array=proposed[lane]
					path.append_array(preview.receiver.travel(lane).slice(1))
					proposed[lane]=path
			if not hits(preview_from_paths(proposed),site,.20).is_empty(): continue
			var gauge=Gauge.new()
			gauge.receiver=preview.receiver
			gauge.setup(f,proposed,preview.counter_buffer_position(0))
			var aisles=Aisles.new()
			aisles.install(f,proposed,gauge,site)
			if aisles.services.size()!=net.aisles.services.size():continue
			result={"site":str(site),"routes":proposed,"services":aisles.services.size()}
			break
		if not result.is_empty():break
	preview.free()
	return result

class RouteView:
	var routes:Dictionary
func preview_from_paths(routes:Dictionary):
	var view=RouteView.new()
	view.routes=routes
	return view

func decision(candidate:Dictionary,j:Dictionary)->String:
	if candidate.size()!=net.routes.size():return "reject_missing_route"
	for lane:String in net.routes:
		if not candidate.has(lane) or candidate[lane].size()<2:return "reject_missing_route"
	# Conservative first version: do not mutate the graph while any freight
	# is on a belt. A future lane-specific relaxation would require evidence
	# for receiver, shared junction, local shuttle, route and mesh equivalence.
	if candidate!=net.routes:
		for lane:String in j.line_load:
			if j.line_load[lane]!=0:return "wait_for_freight"
	return "eligible_for_recheck"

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
	var reroute:=detached_reroute()
	var alternate:Dictionary=reroute.get("routes",{})
	var changed:Array=routes.keys().filter(func(k):return routes.get(k)!=alternate.get(k))
	checks["detached valid eight-lane alternate changes at least one rail with six services"] = alternate.size()==8 and not changed.is_empty() and reroute.get("services",0)==6
	checks["missing alternative rails are a rejection not a wait"] = decision({},j)=="reject_missing_route"
	checks["changed valid routes wait for freight without mutating route or persisted state"] = decision(alternate,j)=="wait_for_freight" and net.routes==routes and net.aisles==previous and FileAccess.get_sha256(disk)==pin and PAIR.all(func(k):return j.line_progress[k]==progress[k] and objects[k].global_position==positions[k])
	checks["identical routes can reach the next admission check while loaded"] = decision(routes,j)=="eligible_for_recheck"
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
	checks["same changed candidate eligible for recheck only after native arrivals"] = decision(alternate,j)=="eligible_for_recheck" and received_once(j)
	checkpoint={"synthetic_obstruction":reroute.get("site","not found"),"changed_lanes":changed,"alternate_service_count":reroute.get("services",0),"progress":progress,"arrivals":arrivals,"dispatches":dispatches,"hoppers":j.hoppers.duplicate(),"cooked":j.cooked}
	print("T11_ROUTE_GATE ",JSON.stringify({"pid":OS.get_process_id(),"checks":checks,"checkpoint":checkpoint,"sha":FileAccess.get_sha256(disk)}))
	await QA.drain_field_audio(self,f)
	f.queue_free()
	for i in 8:await process_frame
	quit(1 if checks.values().has(false) else 0)
