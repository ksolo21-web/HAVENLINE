extends "res://tests/field_route.gd"

const Opening=preload("res://field_opening.tscn")
const METAL:="world1/4/-1/metal/0"
var route_id:=OS.get_environment("ROUTE_ID")
var output:=OS.get_environment("ROUTE_DIR")
var step_name:="setup"
var failed:=""
var observations: Array=[]
var labels: Array=[]
var sources: Array=[]
var chosen_tree
var east_start:=Vector3.ZERO
var frame0:=0
var t:=0
var initial:Dictionary
var final:Dictionary
var start_events:=0
var start_contacts:=0
var cargo0:Dictionary
var prior_receipts:Dictionary
var landings:Array=[]
var received_tokens:Array=[]
var last_event_index:=0
var route_event_timeline:Array=[]
var actor0:=Vector3.ZERO
var tracked_gate
var cues:Array=[]
var phases_done:Array=[]
var returns:Dictionary={}
var health_min:=999
var prev_camera:=Vector3.ZERO
var prelude:=false

func mark(label:String)->void:
	step_name=label
	var r={"step":label,"tick":t,"movie_process":Engine.get_process_frames(),"position":pt(field.actor.global_position),"carry":field.inventory.carried.duplicate(true),"store":field.inventory.stored.duplicate(true)}
	labels.append(r)
	print("ROUTE ",JSON.stringify(r))

func status(message:String)->bool:
	failed=message
	push_warning(message)
	return false

func advance_tick()->void:
	await physics_frame
	t+=1
	for id in sources:
		var active:bool=field.is_source_available(id)
		if not returns.has(id):returns[id]={"empty":-1,"returned":-1}
		if not active and returns[id].empty<0:returns[id].empty=t
		if active and returns[id].empty>=0 and returns[id].returned<0:returns[id].returned=t
	health_min=mini(health_min,field.player_hp)
	for i in range(last_event_index,field.events.size()):
		var row:Dictionary=field.events[i]
		var category:String=row.event
		route_event_timeline.append({"tick":t,"movie_process":Engine.get_process_frames(),"record":row.duplicate(true)})
		if category.begins_with("deplete_") or category.begins_with("drop_"):
			var tokens:Array=[]
			for token in field.drops:
				var drop=field.drops[token]
				if drop.kind==category.get_slice("_",1):
					tokens.append([token,pt(drop.at)])
			received_tokens.append({"at_tick":t,"event":row.duplicate(true),"available_ground_tokens":tokens})
	last_event_index=field.events.size()
	if t%2!=0:return
	var h=field.opening_hud
	var m=field.fuel_salvage
	var born:Dictionary={}
	for id in sources:
		var src=field.lifecycle.loaded.get(id)
		born[id]=[field.is_source_available(id),src.phase if is_instance_valid(src) else "unloaded"]
	var stock:Dictionary={}
	var stock_time:Dictionary={}
	for id in sources:
		stock_time[id]=field.lifecycle.cooling.get(id,0.)
	stock_time["fuel-salvage"]=m.return_left
	for kind in ["wood","stone","metal","fuel","meat"]:
		stock[kind]=field.depot.labels[kind].text
	var coords:Dictionary={}
	for kind in ["wood","stone","metal","fuel"]:
		var bin:Node3D=field.depot.bins[kind]
		coords[kind]={"world":pt(bin.global_position),"camera":str(camera.unproject_position(bin.global_position)),"shelf_shown":bin.is_visible_in_tree()}
	var tick_row={"bay_positions":coords,"tick":t,"movie_process":Engine.get_process_frames(),"step":step_name,"position":pt(field.actor.global_position),"hp":field.player_hp,"music_state":field.sound._state,"living_wolf_count":field.enemies.filter(func(w):return is_instance_valid(w) and w.hp>0).size(),"threat":h.nearby_threat,"warning":h.threat_text.text,"damage":h.damage_text.is_visible_in_tree(),"objective":h.objective.accessibility_name,"objective_bearing_drawn":h.ticket.is_visible_in_tree() and h.ticket.shows_bearing(),"world_action":field.context.descriptor,"gate_open":tracked_gate.target_open,"gate_angle":tracked_gate.angle,"inside":field.field_env.is_inside_camp(field.actor.global_position),"gate":String(tracked_gate.gate_id),"cargo":field.inventory.carried.duplicate(true),"store":field.inventory.stored.duplicate(true),"shelf_labels":stock,"cutaway":field.depot.house.is_interior_visible(),"transfers":field.carry.flights.size(),"cooldown_remaining":stock_time,"source_status":born,"donor_stock":m.supply,"clock":field.world_clock if "world_clock" in field else 0,"same_camera":root.get_camera_3d()==camera}
	var focus_id:String=field.context.descriptor.get("id","")
	var focus_node:Node3D=field.lifecycle.loaded.get(focus_id)
	tick_row["focus_gather_hit_seconds"]=focus_node.get_meta("last_player_gather_hit",-1.) if is_instance_valid(focus_node) else -1.
	tick_row["simulation_time"]=field.simulation_time
	tick_row["game_swing_duration"]=field.character_kit.duration
	var dock=h.camp_dock
	var compass=h.get_node_or_null("HomeCompass")
	if is_instance_valid(compass):
		tick_row["compass_layout"]={"position":[compass.position.x,compass.position.y], "aligned_x":h.counts_area.end.x-compass.size.x, "minimum_x":maxf(h.plate.position.x+h.plate.size.x,h.objective.position.x+h.objective.size.x)+8., "physical_pixels": [root.size.x,root.size.y], "logical_viewport":[root.get_visible_rect().size.x,root.get_visible_rect().size.y]}
	var shown:Dictionary={}
	for k in h.numbers:
		shown[str(k)]={"text":h.numbers[k].text,"visible":h.numbers[k].is_visible_in_tree()}
	var rendered_bins:Dictionary={}
	for k in field.depot.bins:
		var pieces: Array=field.carry.pieces.get("storage/"+str(k),[])
		rendered_bins[k]=pieces.filter(func(n):return is_instance_valid(n) and n.is_visible_in_tree()).size()
	tick_row.merge({"visible_warning":h.threat_text.is_visible_in_tree(),"damage_text":h.damage_text.text if h.damage_text.visible else "","tab":dock.tab,"sheet":dock.subtitle.text if dock.sheet.visible else "","sheet_title":dock.title.text if dock.sheet.visible else "","compass":compass.label.text if compass and compass.is_visible_in_tree() else "","shown_quantities":shown,"modelled_carried":field.carry.presented.duplicate(true),"visible_shelf_meshes":rendered_bins})
	observations.append(tick_row)

func go(goal:Vector3,tolerance:=.38,limit:=580)->bool:
	var best:=INF
	var anchor:=field.actor.global_position as Vector3
	var anchor_tick:=0
	for i in limit:
		var p:Vector3=field.actor.global_position
		var d:=Vector2(p.x-goal.x,p.z-goal.z).length()
		if d<=tolerance:
			steer(Vector2.ZERO)
			return true
		if d<best:best=d
		move_to([goal.x,goal.z],tolerance)
		await advance_tick()
		if i-anchor_tick>=100:
			if field.actor.global_position.distance_to(anchor)<.24:
				return status("Blocked at %s approaching %s from %s in %s"%[field.actor.global_position,goal,anchor,step_name])
			anchor=field.actor.global_position
			anchor_tick=i
	return status("Timed out to %s at %s (best %.2f) in %s"%[goal,field.actor.global_position,best,step_name])

func gather_resource(id:String,kind:String,offset:Vector3)->bool:
	var src=field.lifecycle.loaded.get(id)
	if not is_instance_valid(src):return status("Missing live source "+id)
	var center:Vector3=src.global_position
	var prior:int=field.inventory.carried[kind]
	var goal:=center+offset
	mark("Approach "+id)
	if not await go(goal,.22):return false
	mark("Work "+id)
	for i in 320:
		if returns.get(id,{}).get("empty",-1)>=0:break
		if kind=="wood" and src.phase=="falling":
			var stand:=center+offset.normalized()*3.3
			move_to([stand.x,stand.z],.35)
		else:steer(Vector2.ZERO)
		await advance_tick()
		if i in [82,164,246] and src.phase not in ["falling","credited","mined"]:
			var turn:=float(i)/82.
			var into:=center+offset.rotated(Vector3.UP,turn*.21)
			if not await go(into,.50,125):return false
	if returns.get(id,{}).get("empty",-1)<0:return status("No depletion of "+id+" at "+str(field.actor.global_position)+" src "+str(center))
	mark("Collect "+kind+" from "+id)
	for i in 220:
		var nearest:Variant=null
		var distance:=INF
		for d in field.drops.values():
			if d.kind!=kind:continue
			var at:Vector3=d.at
			if at.distance_to(center)>4.:continue
			var dist:=at.distance_to(field.actor.global_position)
			if dist<distance:
				distance=dist
				nearest=at
		if nearest!=null:move_to([nearest.x,nearest.z],.18)
		else:
			steer(Vector2.ZERO)
			if field.inventory.carried[kind]>prior:break
		await advance_tick()
	return field.inventory.carried[kind]>prior or status("Missing earned "+kind)

func wait_return(id:String)->bool:
	mark("Watch the empty "+id+" return")
	for i in 380:
		steer(Vector2.ZERO)
		await advance_tick()
		if returns.get(id,{}).get("returned",-1)>=0:return true
	return status("No observed return of "+id)

func south()->bool:
	var stone=field.resource_rock
	var pine=chosen_tree
	var wood_id:String=pine.get_meta("field_source_id")
	var stone_id:String=stone.get_meta("field_source_id")
	sources.assign([wood_id,stone_id])
	if not await gather_resource(wood_id,"wood",Vector3(1.35,0,.55)):return false
	if not await wait_return(wood_id):return false
	if not await gather_resource(stone_id,"stone",Vector3(1.6,0,-1.5)):return false
	if not await wait_return(stone_id):return false
	mark("Carry the earned load toward south gate")
	if not await go(Vector3(.4,0,8.3),.55):return false
	return await receiver()

func east()->bool:
	sources.assign([METAL])
	mark("Walk into the streamed eastern ore district")
	if not await go(east_start+Vector3(2.98,0,-2.70),.4):return false
	for i in 12:await advance_tick()
	if not await gather_resource(METAL,"metal",Vector3(1.76,0,-1.76)):return false
	if not await wait_return(METAL):return false
	mark("Travel from the ore district to fuel salvage")
	for wp in [Vector3(131,0,-9),Vector3(106,0,-13),Vector3(78,0,-14),Vector3(48,0,-13),Vector3(26,0,-13),Vector3(16,0,-12.1)]:
		if not await go(wp,.58,900):return false
	var donor=field.fuel_salvage
	mark("Approach real salvage and stop to pry")
	if not await go(donor.SITE+Vector3.RIGHT*1.45,.22):return false
	for i in 320:
		if field.inventory.carried.fuel>0:break
		if donor.supply<donor.MAX_STOCK:
			for d in field.drops.values():
				if d.kind=="fuel":
					move_to([d.at.x,d.at.z],.17)
					break
		else:steer(Vector2.ZERO)
		await advance_tick()
	if field.inventory.carried.fuel<=0:return status("Failed fuel harvest")
	mark("Carry metal and fuel from salvage toward the eastern gate")
	for wp in [Vector3(15.5,0,-10),Vector3(14,0,-6),Vector3(tracked_gate.global_position.x+2.1,0,0)]:
		if not await go(wp,.50):return false
	return await receiver()

func tap(control:Control)->void:
	steer(Vector2.ZERO)
	for pressed in [true,false]:
		var event:=InputEventScreenTouch.new()
		event.index=2
		event.position=control.get_global_rect().get_center()
		event.pressed=pressed
		root.push_input(event,true)
		await advance_tick()

func examine(tab:String)->bool:
	var dock=field.opening_hud.camp_dock
	mark("Read "+tab+" quantities")
	await tap(dock.pack_button if tab=="Pack" else dock.tabs.Storage)
	for i in 72:await advance_tick()
	if dock.tab!=tab:return status("Tap did not open "+tab)
	await tap(dock.close)
	for i in 15:await advance_tick()
	return dock.tab=="" or status("Could not close "+tab)

func receiver()->bool:
	var gate_at:Vector3=tracked_gate.global_position
	var normal:=Vector3.BACK if route_id=="south" else Vector3.RIGHT
	if not await examine("Pack"):return false
	mark("Reach outer gate leaf")
	if not await go(gate_at+normal*1.42,.30):return false
	for j in 80:
		steer(Vector2.ZERO)
		await advance_tick()
		if tracked_gate.target_open and tracked_gate.angle>=1.30:break
	if not tracked_gate.target_open:return status("Gate never opened")
	mark("Cross open "+String(tracked_gate.gate_id)+" into camp")
	if not await go(gate_at-normal*1.17,.30):return false
	if not field.field_env.is_inside_camp(field.actor.global_position):return status("No inside crossing")
	mark("Walk from gate to warehouse with carried supplies")
	if route_id=="south":
		for wp in [Vector3(-1.75,0,3.4),Vector3(-3.2,0,1.3)]:
			if not await go(wp,.43):return false
	else:
		for wp in [Vector3(5.0,0,-1.65),Vector3(1.47,0,-1.87),Vector3(-.9,0,-1.91),Vector3(-2.32,0,-1.24)]:
			if not await go(wp,.43):return false
	mark("Warehouse entry and physical shelf receipts")
	if not await go(Vector3(-3.05,0,-1.9),.40):return false
	for j in 180:
		steer(Vector2.ZERO)
		await advance_tick()
	mark("Walk inside the settled stockhouse")
	if not await go(Vector3(-3.05,0,-2.43),.28):return false
	for j in 54:await advance_tick()
	if not await examine("Storage"):return false
	for j in 30:await advance_tick()
	for k in (["wood","stone"] if route_id=="south" else ["metal","fuel"]):
		if field.inventory.stored[k]<=initial[k]:return status("Missing stored delta for "+k)
	return true

func run()->void:
	field=Opening.instantiate()
	root.add_child(field)
	current_scene=field
	camera=field.camera
	for i in 12:await physics_frame
	for w in field.enemies.duplicate():field.encounters._remove(w)
	field.encounters.remaining=600.
	if not field.inventory.storage_open("metal"):status("Inherited save did not open reinforced warehouse. "+str(field.inventory.build_order))
	origin=root.get_visible_rect().size*Vector2(.17,.68)
	tracked_gate=field.gates[0 if route_id=="south" else 1]
	field.actor.global_position=field.depot.APRON
	camera.global_position=field.actor.global_position+field.camera_follow_offset
	for j in 185:await physics_frame
	chosen_tree=field.resource_tree
	var best:=INF
	for tr in field.trees:
		var at:Vector3=tr.global_position
		if at.z<7 or at.z>21 or at.distance_to(field.resource_rock.global_position)<8.:continue
		var dist:=at.distance_to(Vector3(-11,0,10))
		if dist<best:
			chosen_tree=tr
			best=dist
	print("SELECT_TREE ", chosen_tree.get_meta("field_source_id"), " ",chosen_tree.global_position)
	var start:Vector3=chosen_tree.global_position+Vector3(3.8,0,2.8)
	if route_id=="east":
		var district=field.world_landscape.describe_chunk(Vector2i(4,-1))
		for row in district:
			if String(row.id)==METAL:
				east_start=row.position
				start=east_start+Vector3(4.2,0,-3.2)
	field.actor.global_position=start
	camera.global_position=start+field.camera_follow_offset
	field.character_kit.rest()
	for j in 15:await physics_frame
	if route_id=="south":
		var at:=start+Vector3(2.2,0,1.0)
		field.encounters._add(at,true,854,at)
	initial=field.inventory.stored.duplicate(true)
	cargo0=field.inventory.carried.duplicate(true)
	start_contacts=field.contacts.size();start_events=field.events.size()
	last_event_index=start_events
	prior_receipts=field.inventory.collected.duplicate()
	field.carry.unit_landed.connect(func(kind:String,dest:String):landings.append({"at_tick":t,"process":Engine.get_process_frames(),"kind":kind,"destination":dest,"stored":field.inventory.stored.duplicate(true),"carried":field.inventory.carried.duplicate(true)}))
	field.sound.cue_started.connect(func(key:String,clock:float,voice:int):cues.append([t,Engine.get_process_frames(),key,clock,voice]))
	frame0=Engine.get_process_frames()
	mark("Initial field approach")
	var ok:=false
	if failed.is_empty():
		if route_id=="south":ok=await south()
		else:ok=await east()
	mark("Complete" if ok else "Failed")
	final=field.inventory.stored.duplicate(true)
	var newly_collected:Dictionary={}
	for token in field.inventory.collected:
		if not prior_receipts.has(token):newly_collected[token]=field.inventory.collected[token]
	var result={"source_impact_timeline":route_event_timeline,"ground_receipt_observations":received_tokens,"newly_collected_by_id":newly_collected,"physical_landings":landings,"ok":ok,"error":failed,"route":route_id,"scene":field.scene_file_path,"first_frame":frame0,"last_frame":Engine.get_process_frames(),"start_cargo":cargo0,"initial_stored":initial,"final_stored":final,"final_cargo":field.inventory.carried.duplicate(true),"sources":sources,"return_ticks":returns,"min_hp":health_min,"events":field.events.slice(start_events),"contacts":field.contacts.slice(start_contacts),"voices":cues,"labels":labels,"samples":observations}
	var file=FileAccess.open(output.path_join("Route.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(result));file.close()
	print("RESULT ",ok," ",failed)
	await preload("res://tests/lifecycle_test_profile.gd").drain_field_audio(self,field)
	field.queue_free()
	await process_frame
	await process_frame
	quit(0 if ok else 3)
