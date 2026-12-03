extends "res://tests/field_route.gd"

const Opening=preload("res://field_opening.tscn")
var socket:=StreamPeerTCP.new()
var rows: Array=[]
var frames:=0
var folds:=[]
var layout_samples:=[]

func pinch() -> void:
	var c=root.get_visible_rect().size*Vector2(.58,.46)
	for id in 2:
		var press=InputEventScreenTouch.new()
		press.index=10+id
		press.position=c+Vector2.RIGHT*(1 if id else -1)*30.
		press.pressed=true
		field._input(press)
	for id in 2:
		var drag=InputEventScreenDrag.new()
		drag.index=10+id
		drag.position=c+Vector2.RIGHT*(1 if id else -1)*60.
		field._input(drag)
	for id in 2:
		var lift=InputEventScreenTouch.new()
		lift.index=10+id
		lift.position=c
		field._input(lift)

func press_move() -> void:
	origin=root.get_visible_rect().size*Vector2(.18,.69)
	steer(Vector2(.29,.08))

func layout_receipt(i: int, wolf, center: Vector3) -> Dictionary:
	var hud=field.opening_hud
	var safe: Rect2=hud._safe_rect()
	var rects={}
	var outside=[]
	for ctl in [hud.plate,hud.objective,hud.camp_dock.nav,hud.camp_dock.build,hud.quality,hud.health_text,hud.threat_text,hud.event_caption]:
		if not is_instance_valid(ctl) or not ctl.is_visible_in_tree(): continue
		var box: Rect2=ctl.get_global_rect()
		# The quality button includes transparent touch extensions beyond its painted tile.
		if ctl==hud.quality:box=field.field_camera.quality_plate(ctl)
		rects[ctl.name]=str(box)
		if not safe.grow(5.).encloses(box):outside.append(ctl.name)
	var controls=[hud.plate,hud.objective,hud.camp_dock.nav,hud.camp_dock.build]
	var occlusion={}
	for item in [["lead",field.actor.global_position+Vector3.UP],["quarry",center+Vector3.UP],["wolf",wolf.global_position+Vector3.UP*.6 if is_instance_valid(wolf) else Vector3.INF]]:
		if not item[1].is_finite(): continue
		var projected: Vector2=camera.unproject_position(item[1])
		var covered=[]
		for ctl in controls:
			if ctl.visible and ctl.get_global_rect().has_point(projected):covered.append(ctl.name)
		if not safe.has_point(projected):covered.append("outside")
		occlusion[item[0]]=covered
	return {"tick":i,"raster":str(root.size),"safe":str(safe),"visible_controls":rects,"outside_safe":outside,"subject_occlusion":occlusion,"tab":hud.camp_dock.tab,"objective":hud.objective.accessibility_name}

var cases: Array=[]
var out:=OS.get_environment("R11_OUTPUT")

var exact_hits=[]
func trace_cue(key:String,_clock:float,_channel:int)->void:
	if key not in ["impact_stone","hit"]:return
	var pos:Vector3=field.character_kit.hit_position
	exact_hits.append({"cue":key,"actual_point":str(pos),"geom":str(field.character_kit.hit_geometry.name) if field.character_kit.hit_geometry else "", "camera_projection":str(camera.unproject_position(pos)) if pos.is_finite() else "", "compass":str(field.opening_hud.get_node("HomeCompass").get_global_rect()),"lens":field.get_zoom_ratio(),"world_clock":field.simulation_time})

func projected(geometry:MeshInstance3D)->Dictionary:
	var mesh=geometry.mesh
	var points=[]
	var faces=[]
	for surface in mesh.get_surface_count():
		var data=mesh.surface_get_arrays(surface)
		var offset=points.size()
		for pt in data[Mesh.ARRAY_VERTEX]:
			var q=camera.unproject_position(geometry.to_global(pt))
			points.append([snappedf(q.x,.01),snappedf(q.y,.01)])
		var index=data[Mesh.ARRAY_INDEX]
		if index!=null and index.size()>0:
			for k in index:faces.append(offset+k)
		else:
			for k in mesh.surface_get_array_len(surface):faces.append(offset+k)
	return {"v":points,"i":faces}

func shot(id:String,state:String, wolf, rock, tick_ref:int)->Dictionary:
	var row=layout_receipt(tick_ref,wolf,rock.global_position)
	var raw=root.size
	if state=="moving":
		var hud=field.opening_hud
		var chip=hud.get_node("HomeCompass").get_global_rect()
		row["compass"]=[chip.position.x,chip.position.y,chip.size.x,chip.size.y]
		row["hud_intersections"]=[]
		for ctl in [hud.plate,hud.objective,hud.camp_dock.nav,hud.camp_dock.build,hud.threat_chip,hud.event_caption]:
			if is_instance_valid(ctl) and ctl.visible and chip.intersects(ctl.get_global_rect()):row.hud_intersections.append(ctl.name)
		if chip.intersects(hud.counts_area):row.hud_intersections.append("counts")
		row["safe_contains_compass"]=hud._safe_rect().grow(1.).encloses(chip)
		row["compass_title"]=hud.get_node("HomeCompass").label.text
		row["compass_arrow"]=hud.get_node("HomeCompass").needle.rotation
		row["logical_raster"]=str(root.get_visible_rect().size)
		row["focus"]=str(field.context.descriptor.get("id",""))
		row["focus_kind"]=str(field.context.descriptor.get("kind",""))
		row["ore_name"]=str(rock.name)
		row["ore_id"]=str(rock.get_meta("field_source_id"))
		row["wolf_name"]=str(wolf.name)
		row["ore_hits"]=rock.strikes
		row["accepted"]=field.contacts.duplicate(true)
		row["cue_trace"]=exact_hits.duplicate()
		row["oremesh"]=projected(field.surfaces[rock][0])
		var body=field.surfaces[wolf][0]
		var box: AABB = body.mesh.get_aabb()
		var bounds=Rect2(camera.unproject_position(body.to_global(box.get_endpoint(0))),Vector2.ZERO)
		for n in 8:bounds=bounds.expand(camera.unproject_position(body.to_global(box.get_endpoint(n))))
		row["wolf_box"]=[bounds.position.x,bounds.position.y,bounds.size.x,bounds.size.y]

	row["origin"]=str(origin)
	row["window_pixels"]=str(raw)
	row["state"]=state
	row["touch_id"]=field.touch_id
	row["zoom"]=field.get_zoom_ratio()
	row["carried"]=field.inventory.carried.duplicate(true)
	row["player_physical_speed"]=field.actor.velocity.length()
	row["objective"]=field.opening_hud.objective.accessibility_name
	row["world_clock"]=Engine.get_physics_frames()
	row["ui_scale"]=root.content_scale_factor
	if false:
		RenderingServer.force_draw(false,1./60.)
		var img=root.get_texture().get_image()
		row["native_frame"]=str(img.get_size())
		var ctx=HashingContext.new()
		ctx.start(HashingContext.HASH_SHA256)
		ctx.update(img.get_data())
		row["native_pixel_sha256"]=ctx.finish().hex_encode()
		var actual=img.get_size()
		img.resize(mini(900,actual.x),roundi(float(actual.y)*mini(900,actual.x)/actual.x),Image.INTERPOLATE_LANCZOS)
		var file=id+"-"+state+".jpg"
		row["file"]=file
		row["file_error"]=img.save_jpg(out.path_join(file),.82)
	return row

func run()->void:
	var table=[["phone_16_9",2400,1080],["phone_20_9",2400,1080],["tablet_16_10",2560,1600],["tablet_4_3",2732,2048],["foldable_outer",2520,1080],["foldable_inner",2208,1768],["phone_actual_16_9",1920,1080]]
	field=Opening.instantiate()
	root.add_child(field)
	current_scene=field
	camera=field.camera
	for i in 12:await physics_frame
	for enemy in field.enemies.duplicate():field.encounters._remove(enemy)
	field.encounters.remaining=360
	for key in ["large_ui","reduced_motion","captions"]:
		if not field.access.values[key]:assert(field.change_accessibility(key))
	for kind in ["wood","wood","wood","meat","meat","stone"]:
		field.inventory.collect("R11-fixture-%d"%field.inventory.carried.values().reduce(func(a,b):return a+b,0),kind)
	field.carry.sync()
	var ore=field.resource_rock
	var home=ore.global_position+Vector3(1.9,0,-1.55)
	field.actor.global_position=home
	camera.global_position=home+field.camera_follow_offset
	field.character_kit.rest()
	var at=home+Vector3(3.1,0,2)
	var wolf=field.encounters._add(at,false,854,at)
	field.sound.cue_started.connect(trace_cue)
	var idx:=0
	for pair in table:
		var px=Vector2i(pair[1],pair[2])
		root.size=px
		await process_frame
		await process_frame
		if idx==0 and OS.get_environment("COMPASS_ZOOM")=="2":pinch()
		var lap={}
		origin=root.get_visible_rect().size*Vector2(.18,.69)
		steer(Vector2(.34 if idx%2==0 else -.34,.08))
		for j in 6:
			await physics_frame
			await process_frame
		lap["moving"]=shot(pair[0],"moving",wolf,ore,idx)
		var ledger=field.inventory.snapshot()
		ledger.world=field.lifecycle.snapshot()
		field.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
		paused=true
		await process_frame
		lap["paused"]=shot(pair[0],"paused",wolf,ore,idx)
		var disk=preload("res://field_save.gd").new()
		var restored=preload("res://field_inventory.gd").new()
		var disk_ok: bool=restored.configure(field.inventory.configured_costs) and disk.configure(OS.get_cmdline_user_args()) and disk.load_into(restored)==OK and disk.revision==field.field_save.revision and disk.revision.length()==64
		var restored_state=restored.snapshot()
		var economics: bool=ledger.carried==restored_state.carried and ledger.stored==restored_state.stored and ledger.paid==restored_state.paid and ledger.collected==restored_state.collected
		paused=false
		field.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
		last_input=Vector2.ZERO
		touch_held=false
		origin=root.get_visible_rect().size*Vector2(.18,.69)
		steer(Vector2(.22,.14))
		var receipt={"id":pair[0],"declared_logical_size":[pair[1],pair[2]],"presentation":lap,"pointer_released":lap.paused.touch_id==-1,"resumed_pointer":field.touch_id,"immediate_ledger_unchanged":ledger==field.inventory.snapshot(),"separate_reader_verified":disk_ok,"saved_economy_matches":economics,"disk_revision":disk.revision,"options":field.access.values.duplicate()}
		steer(Vector2.ZERO)
		cases.append(receipt)
		idx+=1
		print("R11_CASE ",pair[0])
	var f=FileAccess.open(out.path_join("Static-device-coverage.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"rows":cases,"physical":false,"method":"desktop render at exact declared pixel rasters; synthetic application pause while harvesting; same game camera, two touch pinch and ordinary movement"}, "  "))
	f.close()
	quit()
