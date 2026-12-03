extends "res://tests/field_route.gd"

var observations := []
var checkpoints := {}
var output := OS.get_environment("OPENING_DIR")
var probe:Node
var can_render := OS.get_environment("OPENING_RENDER")=="1"

func capture(label:String)->void:
	if checkpoints.has(label):return
	checkpoints[label]={"tick":tick,"native_frame":Engine.get_process_frames()}
	if can_render:
		RenderingServer.force_draw(false,0.)
		root.get_texture().get_image().save_jpg(output.path_join(label+".jpg"),.97)

func run()->void:
	field=load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	current_scene=field
	camera=field.camera
	probe=load(get_script().resource_path.get_base_dir().path_join("input_audit_probe.gd")).new()
	probe.install(field,func():return {"tick":tick,"phase":"First harvest"})
	for j in 12:await physics_frame
	origin=root.get_visible_rect().size*Vector2(.17,.68)
	var opening:Vector3=field.actor.global_position
	var tree=field.resource_tree
	var id:String=tree.get_meta("field_source_id")
	var center:Vector3=tree.global_position
	var approach:=center+(opening-center).slide(Vector3.UP).normalized()*1.65
	var changed:=-1
	var first_wood:=-1
	var last_phase:=""
	var last_events:=0
	var first_event_frames:={}
	var frames_since_fall:=0
	capture("01-Fresh-world")
	for i in 1500:
		tick=i
		var now:Vector3=field.actor.global_position
		var phase:String=tree.phase
		var available:bool=field.is_source_available(id)
		if not available and changed<0:changed=i
		var amount:int=field.inventory.carried.get("wood",0)
		if amount>0 and first_wood<0:
			first_wood=i
			capture("05-Wood-in-pack")
		if phase!=last_phase:
			print("TREE ",i," ",phase," position ",now," center ",center)
			last_phase=phase
		if phase=="falling":
			frames_since_fall+=1
			if frames_since_fall==12:capture("03-Falling")
		for j in range(last_events,field.events.size()):
			var e:Dictionary=field.events[j]
			if not first_event_frames.has(e.event):first_event_frames[e.event]=i
			if e.event=="impact_wood":capture("02-Axe-contact")
		last_events=field.events.size()
		if not available and phase!="falling":capture("04-Cleared-site")
		if i%2==0:
			observations.append({"tick":i,"frame":Engine.get_process_frames(),"tree_phase":phase,"source_available":available,"wood":amount,"axes":field.character_kit.count,"position":pt(now),"joystick":str(last_input),"loose":field.drops.size(),"hp":field.player_hp,"hud":field.opening_hud.objective.accessibility_name})
		if first_wood>=0 and changed>=0 and available:
			capture("06-Regrown");break
		if changed<0:
			move_to([approach.x,approach.z],.20)
		else:
			var dest:=Vector3.INF
			for d in field.drops.values():
				if d.kind=="wood" and d.at.distance_to(center)<5. and (not dest.is_finite() or now.distance_to(d.at)<now.distance_to(dest)):
					dest=d.at
			if dest.is_finite():move_to([dest.x,dest.z],.15)
			else:steer(Vector2.ZERO)
		await physics_frame
	steer(Vector2.ZERO)
	probe.write(output.path_join("Viewport-input.json"))
	var result={"opening_position":pt(opening),"target":id,"tree_position":pt(center),"first_wood":first_wood,"first_empty":changed,"axe_count":field.character_kit.count,"ordinary_input_only":true,"checkpoints":checkpoints,"first_events":first_event_frames,"readings":observations,"game_events":field.events}
	var f:=FileAccess.open(output.path_join("First-harvest.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(result));f.close()
	print("OPENING ",checkpoints," count ",field.character_kit.count," first wood ",first_wood)
	quit(0 if first_wood>=0 and field.character_kit.count==1 and checkpoints.has("06-Regrown") else 1)
