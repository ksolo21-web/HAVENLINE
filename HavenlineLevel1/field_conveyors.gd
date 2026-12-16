extends Node3D
## The same routed centerline drives the real load and its rail hardware.
const Market=preload("res://field_market.gd")
const Rules=preload("res://field_settlement.gd")
const Logistics=preload("res://field_logistics.gd")
const Progress=preload("res://field_progression.gd")
const Art=preload("res://field_art.gd")
const PRODUCT_FORM := {"stored_meal": "meal", "meal_to_store": "meal"}
const LANES=Logistics.LANES
const SPEED:=3.6
const COOKER_HEADWAY:=.62
const SHARED_RETURN := {"wood": "planks", "planks": "wood", "stone": "blocks", "blocks": "stone"}
const SERIAL_FOOD_LANES := ["meat", "meal_to_store", "stored_meal"]
const SHELVES={"planks":Vector3(-1.15,.39,.25),"blocks":Vector3(-1.15,.39,-.56),"meal":Vector3(.04,.98,-.92)}
var world
var loop
var goods:Dictionary={}
var paths:Dictionary={}
var lengths:Dictionary={}
var shelf_items:Dictionary={}
var purchase_count:=-1
var counter_was_open:=false
var wing_flights := {}
var blocked_lane:String=""
var network
# Warden issue 7 (0.10.8): a purchase is detected on its own frame (building spawn,
# rise, sparks, save request) and the network rebuild runs on a later frame,
# coalescing purchases that land within MAX_REBUILD_DEFER_FRAMES.
const MAX_REBUILD_DEFER_FRAMES:=2
var rebuild_seen_frame:=-1
var rebuild_first_seen_frame:=-1
var rebuild_signature:=[]
var frame_clock:Callable=Callable()
var layout_rebuild_now:=false
func _frame()->int:
	return int(frame_clock.call()) if frame_clock.is_valid() else Engine.get_physics_frames()
## True when the rebuild should wait for a later frame.
func _defer_rebuild(signature:Array)->bool:
	if not world.field_ready:return false
	var now:=_frame()
	if signature!=rebuild_signature:
		rebuild_signature=signature
		rebuild_seen_frame=now
		if rebuild_first_seen_frame<0:rebuild_first_seen_frame=now
	if rebuild_first_seen_frame>=0 and now-rebuild_first_seen_frame>=MAX_REBUILD_DEFER_FRAMES:return false
	return now==rebuild_seen_frame
func _rebuild_done()->void:
	rebuild_seen_frame=-1
	rebuild_first_seen_frame=-1
	rebuild_signature=[]
var menu=preload("res://field_automation_menu.gd").new()
signal route_changed(lane:String, world_points:PackedVector3Array)

func setup(host,settlement)->void:
	world=host
	loop=settlement
	name="PaidCampConveyors"
	world.opening_hud.add_child(menu)
	menu.install(world)
	network=preload("res://field_conveyor_network.gd").new()
	add_child(network)
	network.install(world)
	for lane:String in LANES:
		var item: Node3D = Art.make(PRODUCT_FORM.get(lane, lane))
		item.name=lane.capitalize()+"InTransit"
		add_child(item)
		item.hide()
		goods[lane]=item
	for product:String in SHELVES:
		var bay:=Node3D.new()
		bay.name=product.capitalize()+"Storage"
		world.depot.house.add_child(bay)
		bay.position=SHELVES[product]
		shelf_items[product]=bay
		var size := Art.unit_extents(product)
		for i in 4:
			var item := Art.make(product)
			bay.add_child(item)
			item.position = Vector3(0., floori(i / 2.) * size.y, (i % 2 - .5) * (size.z + .015))
			item.hide()

func buffer_position(slot:int=0)->Vector3:
	return network.counter_buffer_position(slot) if world.inventory.complete(Progress.FOOD_LINE) else world.counter.delivery_position(slot)

func line_live(lane:String)->bool:
	# A pre-campaign serial installation keeps its original purchase scope.
	var campaign_orders: bool = world.inventory.campaign and int(world.inventory.settlement.level) >= 7
	return Logistics.allowed(lane,world.inventory.build_order,campaign_orders)

func _layout_changed()->void:
	purchase_count=-1
	# 0.10.10: a relocation or save restore is not a purchase; rebuild on the
	# next refresh_paths() call (0.10.7 behaviour) instead of deferring it.
	layout_rebuild_now=true

func shelf_position(product:String)->Vector3:
	return world.depot.house.to_global(SHELVES[product])

func refresh_paths()->void:
	if not network:return
	var layout=world.camp_layout
	if not layout.layout_changed.is_connected(_layout_changed):layout.layout_changed.connect(_layout_changed)
	var count:int=world.inventory.build_order.size()
	if purchase_count==count and counter_was_open==world.counter.active:return
	if not layout_rebuild_now and _defer_rebuild([count,world.counter.active]):return
	layout_rebuild_now=false
	_rebuild_done()
	purchase_count=count
	counter_was_open=world.counter.active
	var live:Array[String]=[]
	for lane:String in LANES:
		if line_live(lane):live.append(lane)
	var previous_aisles = network.aisles
	var physical:Dictionary=network.rebuild(live)
	for port in wing_flights.keys():
		if not network.wing_tracks.has(port):
			wing_flights[port].model.queue_free()
			wing_flights.erase(port)
	if world.field_ready and network.aisles and previous_aisles != network.aisles:
		# The last payment can install a bench or rail under the person paying.
		# Check only on an actual rebuild; retain the live joystick gesture.
		world.clear_installed_floor(network.aisles)
	blocked_lane=""
	for lane:String in LANES:
		var route:PackedVector3Array=physical.get(lane,PackedVector3Array()).duplicate()
		if route.size()>=2:
			var local:PackedVector3Array=network.local_transfer(lane)
			if local.size()>1:
				if lane in Logistics.RAW or lane=="stored_meal":
					local.append_array(route.slice(1))
					route=local
				else:
					route.append_array(local.slice(1))
		if lane in live and route.size()<2 and blocked_lane.is_empty():
			if not network.uses_catalog_tracks() or lane in ["meal", "wood", "stone", "planks", "blocks"]:
				blocked_lane = lane
		paths[lane]=route
		var length:=0.
		for i in range(1,route.size()):length+=route[i].distance_to(route[i-1])
		lengths[lane]=length
		route_changed.emit(lane,route)
	if network.uses_catalog_tracks():
		_reconcile_shared_loads()

func _reconcile_shared_loads() -> void:
	var book = world.inventory
	var journal: Dictionary = book.settlement
	var changed := false
	for lane: String in ["meat", "stored_meal", "meal_to_store", "wood", "stone"]:
		var load_count := int(journal.line_load[lane])
		if load_count == 0: continue
		var no_track: bool = lengths[lane] <= 0.0
		var opposite_loaded := SHARED_RETURN.has(lane) and int(journal.line_load[SHARED_RETURN[lane]]) > 0
		if not no_track and not opposite_loaded: continue
		if lane in Logistics.RAW:
			book.stored[lane] += load_count
		elif lane == "stored_meal":
			journal.product_store.meal += load_count
		# An in-flight roast to storage reserves the cooker output in place.
		# Clearing that reservation makes it available at the cooker again.
		journal.line_load[lane] = 0
		journal.line_progress[lane] = 0.0
		changed = true
	if changed:
		world._persist_world.call_deferred()

func _sample(lane:String,progress:float)->Vector3:
	var route:PackedVector3Array=paths[lane]
	var target:float=progress*lengths[lane]
	for i in range(1,route.size()):
		var section:=route[i].distance_to(route[i-1])
		if target<=section and section>.00001:return route[i-1].lerp(route[i],target/section)
		target-=section
	return route[-1]

func _place_cargo(lane:String,unit:Node3D,t:float)->void:
	var serving:=lane in ["meal","stored_meal"]
	var station=network.receiver if serving else null
	var rank:int=world.inventory.settlement.counter_stock
	if station:
		# Only the free tail of the assigned column moves. A stopped portion
		# never travels through the one already waiting in front of it.
		t*=1.-station.ROW_PITCH*clampi(rank/2,0,3)/lengths[lane]
	elif serving and rank>0:
		# Stop the next portion behind the occupied slot. Leave the rest of
		# the route on the same centerline used for its reservation clock.
		var reserved:float=network.counter_buffer_position(0).distance_to(network.counter_buffer_position(1))
		t=minf(t,1.-reserved/lengths[lane])
	unit.global_position=_sample(lane,t)
	var radius:float=.055/lengths[lane]
	var tangent:=_sample(lane,minf(1.,t+radius))-_sample(lane,maxf(0.,t-radius))
	var flat:=Vector3(tangent.x,0,tangent.z)
	# A vertical dock lift translates the carrier while keeping it upright.
	if flat.length_squared()<.00001:return
	if absf(tangent.y)>flat.length():tangent=flat
	var long_axis:=tangent.normalized()
	var across:=long_axis.cross(Vector3.UP).normalized()
	var basis:=Basis(long_axis,across.cross(long_axis).normalized(),across)
	if station and station.inset(unit.global_position):
		var arrival_slot:int=world.inventory.settlement.market.sold.meal+world.inventory.settlement.counter_stock
		basis=station.cargo_basis(unit.global_position,tangent)
		unit.global_position=station.freight_position(unit.global_position,arrival_slot)
	unit.global_basis=basis

func _demand(j:Dictionary)->int:
	var orders:=0
	for guest in world.counter.queue:
		if int(guest.order)<=int(j.served):continue
		if int(guest.order)==int(j.market.order.get("id",0)):
			orders+=int(j.market.order.goods.get("meal",0))
		else:
			orders+=1
	var promised:int=j.counter_stock+j.line_load.meal+j.line_load.stored_meal
	return maxi(0,orders-promised)

func unclaimed_orders()->int:
	return _demand(world.inventory.settlement)

func buffer_capacity() -> int:
	return network.receiver.CAPACITY if network and network.receiver else Rules.COUNTER_RACK_CAPACITY

func _buffer_needs_meal(j:Dictionary)->bool:
	return world.counter.active and j.counter_stock < buffer_capacity() and not Logistics.merge_busy(j)

func _launch(lane:String)->bool:
	var book=world.inventory
	var j:Dictionary=book.settlement
	if not line_live(lane) or lengths.get(lane,0.)<=0. or j.line_load[lane]!=0:return false
	if network.uses_catalog_tracks() and SHARED_RETURN.has(lane):
		if j.line_load[SHARED_RETURN[lane]] > 0: return false
	if lane=="meal" or lane=="meal_to_store":
		# The two destinations share the cooker's physical discharge throat.
		var other:="meal_to_store" if lane=="meal" else "meal"
		if j.line_load[other]>0 and float(j.line_progress[other])*float(lengths.get(other,0.))<COOKER_HEADWAY:return false
	if lane in Logistics.RAW:
		if not network.uses_catalog_tracks() and (lane=="wood" and j.line_load.stone>0 or lane=="stone" and j.line_load.wood>0):return false
		if world.carry.available_on_shelf(lane)<1 or not loop.available_to_feeder(lane):return false
		book.stored[lane]-=1
	elif lane in Logistics.INPUT_FOR:
		if not network.uses_catalog_tracks() and (lane=="planks" and j.line_load.blocks>0 or lane=="blocks" and j.line_load.planks>0):return false
		if Logistics.rack(j,Logistics.INPUT_FOR[lane])<1 or not Logistics.receiving_space(j,lane):return false
	elif lane=="meal_to_store":
		if Rules.waiting_roasts(j)<1 or not Logistics.receiving_space(j,"meal"):return false
		# A full buffer, an occupied merge or a disconnected express path
		# diverts the next roast to storage. Orders decide the sale only.
		if lengths.get("meal",0.)>0. and _buffer_needs_meal(j):return false
	else:
		if not _buffer_needs_meal(j):return false
		if lane=="stored_meal":
			if loop.exchange._shelf_amount("meal")<1:return false
			j.product_store.meal-=1
		else:
			if Rules.waiting_meals(j) < 1: return false
			var fish: Dictionary = j.get(Rules.FISH_MEAL, {})
			if int(fish.get("ready", 0)) > 0:
				fish.ready -= 1
				fish.on_belt = true
	j.line_load[lane]=1
	j.line_progress[lane]=0.
	j.dispatch_cursor=(LANES.find(lane)+1)%LANES.size()
	return loop.commit_receipt("conveyor_dispatch",paths[lane][0],"carry")

func _arrive(lane:String)->bool:
	var j:Dictionary=world.inventory.settlement
	if j.line_load[lane]!=1 or j.line_progress[lane]<1.:return false
	var destination:Vector3=paths[lane][-1]
	if lane in Logistics.RAW:
		if world.encounters.is_machine_down(lane) or j.hoppers[lane]>=Rules.HOPPER_CAPACITY:return false
		j.hoppers[lane]+=1
	elif lane=="meal" or lane=="stored_meal":
		if j.counter_stock>=buffer_capacity():return false
		if network.receiver:destination=network.counter_buffer_position(network.receiver.position_in_queue(j.counter_stock,j.market.sold.meal))
		var fish: Dictionary = j.get(Rules.FISH_MEAL, {})
		if lane == "meal" and fish.get("on_belt", false):
			fish.counter.append(int(j.market.sold.meal) + int(j.counter_stock))
			fish.on_belt = false
		Market.add_to_counter(j,"meal",1)
	else:
		var product: String="meal" if lane=="meal_to_store" else lane
		if j.product_store[product]>=Logistics.SPACE[product]:return false
		j.product_store[product]+=1
	j.line_load[lane]=0
	j.line_progress[lane]=0.
	var kind:String=Logistics.INPUT_FOR.get(lane,lane if lane in Logistics.RAW else "meat")
	return loop.commit_receipt("conveyor_delivery",destination,"deposit_"+kind)

func advance(dt:float)->void:
	if not world.inventory.complete(Progress.SUPPLY_LINE) and not world.inventory.complete(Progress.FOOD_LINE):
		present() # Show hand-delivered dishes and warehouse products before automation.
		return
	refresh_paths()
	if not wing_flights.is_empty(): advance_wings(dt)
	var cursor:int=world.inventory.settlement.dispatch_cursor
	for i in LANES.size():
		var lane:String=LANES[(cursor+i)%LANES.size()]
		if world.persist_blocked:break
		if not line_live(lane) or lengths.get(lane,0.)<=0.:continue
		var j:Dictionary=world.inventory.settlement
		if j.line_load[lane]==0:_launch(lane)
		elif dt>0 and _can_advance(lane, j):
			j.line_progress[lane]=minf(1.,float(j.line_progress[lane])+SPEED*dt/float(lengths[lane]))
			if j.line_progress[lane]>=1.:_arrive(lane)
	present()

# The food shuttle is reversible. A second job can reserve its dock while
# the carrier is on the other run, including across a save/reopen.
func _can_advance(lane: String, journal: Dictionary) -> bool:
	if lane not in SERIAL_FOOD_LANES or not network.uses_catalog_tracks():
		return true
	if journal.line_progress[lane] > 0.0:
		return true
	for other: String in SERIAL_FOOD_LANES:
		if other == lane or journal.line_load[other] == 0:
			continue
		var progress: float = journal.line_progress[other]
		if progress > 0.0 and progress < 1.0:
			return false
	return true

func present()->void:
	var j:Dictionary=world.inventory.settlement
	for lane:String in LANES:
		var unit:Node3D=goods[lane]
		unit.visible=j.line_load[lane]>0 and lengths.get(lane,0.)>0.
		if unit.visible:_place_cargo(lane,unit,float(j.line_progress[lane]))
	network.present_lifts(goods)
	network.set_buffer_full(j.counter_stock>=buffer_capacity())
	for product:String in SHELVES:
		var bay:Node3D=shelf_items[product]
		bay.visible=world.depot.house.is_interior_visible()
		var incoming: int = world.settlement_loop.exchange.incoming_at("shelf",product)
		var landed := int(j.product_store[product])-incoming
		for i in bay.get_child_count():bay.get_child(i).visible=i<landed

# The source retains ownership until arrival. Cancelling or loading mid-flight
# loses no bundle and never creates an extra v18 ledger entry.
func offer_wing(port: String) -> bool:
	if not network.wing_tracks.has(port) or wing_flights.has(port) or world.persist_blocked: return false
	var row: Dictionary = world.field_env.wing_ports.active[port]
	var book = world.inventory
	if row.kind == "meal":
		if book.settlement.held_meal < 1: return false
	elif book.carried.get(row.kind,0) < 1: return false
	var item: Node3D = Art.make(row.kind)
	add_child(item)
	item.global_position = network.wing_tracks[port][0] + Vector3.UP * 0.12
	wing_flights[port] = {"model":item,"distance":0.0,"kind":row.kind}
	return true

func advance_wings(dt: float) -> void:
	if dt <= 0 or world.persist_blocked: return
	for port in wing_flights.keys():
		var flight: Dictionary = wing_flights[port]
		var path: PackedVector3Array = network.wing_tracks[port]
		flight.distance += SPEED * dt
		var remaining: float = flight.distance
		for i in range(1,path.size()):
			var length := path[i-1].distance_to(path[i])
			if remaining < length:
				flight.model.global_position = path[i-1].lerp(path[i],remaining/length) + Vector3.UP * 0.12
				break
			remaining -= length
			if i != path.size()-1: continue
			flight.model.global_position = path[-1] + Vector3.UP * 0.12
			var book = world.inventory
			var j: Dictionary = book.settlement
			var moved := false
			if flight.kind == "meal":
				if j.counter_stock >= buffer_capacity(): break
				if j.held_meal > 0:
					j.held_meal -= 1
					Market.add_to_counter(j,"meal",1)
					moved = true
			elif flight.kind == "stone":
				if j.hoppers.stone >= Rules.HOPPER_CAPACITY or world.encounters.is_machine_down("stone"): break
				if book.carried.stone > 0:
					book.carried.stone -= 1
					j.hoppers.stone += 1
					moved = true
			else:
				moved = book.deposit(flight.kind)
			wing_flights.erase(port)
			flight.model.queue_free()
			if moved:
				loop.commit_receipt("conveyor_delivery",path[-1],"carry")
				if world.persist_blocked: return
