extends SceneTree
## Exercise the field guidance, actual source registry and concurrent combat notices.
const Session = preload("res://tests/lifecycle_test_profile.gd")
var field
var hud
var compass
var passed := {}
var records := {}
var output := OS.get_environment("HAVENLINE_CLARITY_PROOF")

func _initialize() -> void:
	if not Session.isolated(self,"res://tests/qa_field_clarity.gd"):call_deferred("run")

func check(id:String, condition:bool) -> void:
	passed[id]=condition
	if not condition:push_error(id)

func position_at(feet:Vector3) -> void:
	field.actor.global_position=feet
	field.actor.velocity=Vector3.ZERO
	field.camera.global_position=feet+field.camera_follow_offset
	field.camera.force_update_transform()
	field.runner_requested_motion=false
	field.context.reset()

func pay(id:String) -> void:
	for kind:String in field.inventory.remaining(id):
		for unit in int(field.inventory.remaining(id)[kind]):
			field.inventory.collect("clarity-%s-%s-%d"%[id,kind,unit],kind)
			field.inventory.payment(id,kind,false)
	field._finish_purchase(id)

func shot(id:String) -> void:
	if output.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame
	RenderingServer.force_draw(false,1./60.)
	root.get_texture().get_image().save_jpg(output.path_join(id+".jpg"),.94)

func run() -> void:
	field=load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	hud=field.opening_hud
	compass=hud.get_node("HomeCompass")
	for i in 4:await physics_frame
	field.set_physics_process(false)
	var n:=0
	for material:String in ["wood","stone","slate","coal","metal"]:
		var mesh_id:="clarity-source-"+str(n)
		var source:Node3D=field.add_resource_source(mesh_id,material,Vector2(74.+n*12.,68.))
		position_at(source.global_position+Vector3(.45,0,0))
		for i in 10:field.context.tick(field,1./60.)
		field._refresh_hud_field(false)
		var action:="Chop wood" if material=="wood" else "Mine "+String(field.inventory.TITLES[material]).to_lower()
		check("typed "+material, field.context.selected()==mesh_id and field.context.feedback(field)==action and hud.prompt.text==action and hud.objective.accessibility_name==action)
		n+=1
	field.context.descriptor={"kind":"gather","id":"clarity_source_removed","state":"active"}
	check("unregistered focus cannot name another source",field.context.feedback(field).is_empty())
	field.context.descriptor={"kind":"gather","id":field.fuel_salvage.ID,"state":"active"}
	check("crude oil retains its extraction label",field.context.feedback(field)=="Extract crude oil")
	field.context.descriptor={"kind":"enemy","id":"wolf","state":"active"}
	check("hostile focus retains priority",field.context.feedback(field)=="Defending")
	for id:String in ["center_hearth","expansion_1","storage_wood"]:pay(id)
	field._apply_hearth(true,false)
	field.reveal_countdown=-1.
	var gate:Node3D=field.gates[0]
	var exterior:=gate.global_position+Vector3.BACK*3.0
	var interior:=gate.global_position+Vector3.FORWARD*.92
	position_at(exterior)
	compass.refresh()
	check("empty pack keeps camp-gate guidance",compass.visible and compass.destination=="Camp gate")
	field.inventory.collect("clarity-carried-log","wood")
	field.carry.sync(true)
	field._refresh_hud_field(false)
	compass.refresh()
	var apron:Vector3=field.depot.apron.global_position
	var route:PackedVector2Array=field.camp_layout.walking_path(gate.global_position,apron)
	var length:float=compass.route.distance
	for i in range(1,route.size()):length+=route[i-1].distance_to(route[i])
	check("eligible loaded pack gives purpose before gate",compass.destination=="Storehouse" and compass.label.accessibility_name.begins_with("Storehouse via camp gate") and compass.meters==roundi(length))
	var pinned:=String(field.build_hint("storage_stone"))
	hud.field_status(field.inventory.carried,pinned)
	compass.refresh()
	check("cargo keeps real purchase and cost with one drawn and spoken bearing",not hud.ticket.bearing.is_empty() and not hud.ticket.shows_bearing() and not hud.objective.accessibility_name.contains(hud.ticket.bearing) and hud.objective.accessibility_name.contains("Reinforce storehouse") and hud.objective.accessibility_name.contains("wood"))
	records["outdoor"]={"label":compass.label.text,"accessible":compass.label.accessibility_name,"route_metres":length,"gate":compass.route.gate_index,"intent":field.context.descriptor,"danger":hud.nearby_threat,"eligible":field.context.can_unload(field),"carried":field.inventory.carried.duplicate(),"tier":field.depot.house.tier}
	var before_path:PackedVector2Array=compass.cargo_path
	var costs:Array[int]=[]
	for sample in 120:
		var begin:=Time.get_ticks_usec()
		compass.refresh()
		costs.append(Time.get_ticks_usec()-begin)
	costs.sort()
	records["stationary_compass_p95_us"]=costs[114]
	check("stationary gate-tail path reused across 120 updates",is_same(before_path,compass.cargo_path))
	field.gates[0].set_earned(false)
	compass.refresh()
	check("closed gate immediately chooses other cargo path",compass.destination=="Storehouse" and compass.cargo_gate==1 and compass.route.gate_index==1)
	field.gates[0].set_earned(true)
	compass.refresh()
	check("reopened nearer gate is immediate",compass.cargo_gate==0)
	var revision:int=field.camp_layout.route_revision
	for id:String in ["storage_stone","storage_meat","expansion_2"]:pay(id)
	field._apply_hearth(true,false)
	field.reveal_countdown=-1.
	exterior=gate.global_position+Vector3.BACK*3.
	interior=gate.global_position+Vector3.FORWARD*.92
	position_at(exterior)
	field._refresh_hud_field(false)
	compass.refresh()
	records["after_expansion"]={"layout_revision":field.camp_layout.route_revision,"cached_revision":compass.cargo_revision,"before":revision,"build_count":field.inventory.build_order.size(),"gate":compass.cargo_gate,"visible":compass.visible,"caption":compass.label.text}
	check("paid expansion invalidates old gate tail",compass.cargo_revision==field.camp_layout.route_revision and compass.cargo_revision>revision and compass.cargo_build_count==field.inventory.build_order.size() and compass.cargo_origin.is_equal_approx(Vector2(gate.global_position.x,gate.global_position.z)))
	var original:Vector2=field.camp_layout.center("storage_wood")
	var relocated:=false
	for z in range(-6,4):
		for x in range(-7,6):
			var site:=Vector2(x+.25,z+.25)
			if site.distance_to(original)<1.:continue
			if field.camp_layout.reason("storage_wood",site).is_empty():
				relocated=field.camp_layout.relocate("storage_wood",site)
				if relocated:break
		if relocated:break
	field._refresh_hud_field(false)
	compass.refresh()
	records["after_relocation"]={"relocated":relocated,"before":str(original),"new":str(field.camp_layout.center("storage_wood")),"layout_revision":field.camp_layout.route_revision,"cached_revision":compass.cargo_revision,"caption":compass.label.text,"persist_blocked":field.persist_blocked}
	check("relocated house invalidates gate tail",relocated and compass.destination=="Storehouse" and compass.cargo_revision==field.camp_layout.route_revision and compass.cargo_apron.is_equal_approx(Vector2(field.depot.apron.global_position.x,field.depot.apron.global_position.z)))
	apron=field.depot.apron.global_position
	hud.set_threat(true);compass.refresh()
	check("danger outside preserves existing safety route",compass.destination=="Camp gate")
	check("pinned purchase bearing returns when cargo route clears",hud.ticket.shows_bearing() and hud.objective.accessibility_name==hud.objective_message)
	hud.set_threat(false)
	hud.camp_dock.tracking="home";hud.camp_dock.tracking_name="Camp center";compass.refresh()
	check("explicit tracking wins",compass.label.text.begins_with("Camp center") and not hud.ticket.shows_bearing() and not hud.objective.accessibility_name.contains(hud.ticket.bearing))
	hud.camp_dock.tracking=""
	position_at(interior)
	compass.refresh()
	check("cargo continues to purchased house inside",compass.visible and compass.destination=="Storehouse" and compass.label.accessibility_name.begins_with("Storehouse,"))
	var inside_origin:Vector2=compass.cargo_origin
	var next_point:Vector2=compass.cargo_path[1]
	var small:=inside_origin.move_toward(next_point,.04)
	field.actor.global_position=Vector3(small.x,0,small.y)
	compass.refresh()
	check("small indoor step reuses legal path",compass.cargo_origin==inside_origin)
	var big:=inside_origin.move_toward(next_point,.26)
	field.actor.global_position=Vector3(big.x,0,big.y)
	compass.refresh()
	check("indoor path recomputes past movement threshold",compass.cargo_origin.is_equal_approx(big))
	hud.set_threat(true);compass.refresh()
	check("danger suppresses indoor cargo guidance",not compass.visible)
	hud.set_threat(false)
	field.context.descriptor={"kind":"build","id":"pad:expansion_2","state":"acquiring"};compass.refresh()
	check("a purchase retains the focus",not compass.visible)
	field.context.reset()
	field.inventory.settlement.withdrawn.wood=1;compass.refresh()
	check("purposefully withdrawn load retains spending freedom",not compass.visible)
	field.inventory.settlement.withdrawn.erase("wood")
	position_at(apron);compass.refresh()
	check("loading area clears the return route",not compass.visible)
	position_at(exterior)
	field._refresh_hud_field(false)
	var selected_stone:Node3D=field.resource_rock
	position_at(selected_stone.global_position+Vector3(0,0,.72))
	for i in 10:field.context.tick(field,1./60.)
	field._refresh_hud_field(false)
	check("active starter bank names its actual material",hud.prompt.text=="Mine stone")
	await shot("mining-stone")
	position_at(exterior)
	field._refresh_hud_field(false)
	for entry in [[Vector2i(393,873),"fold"],[Vector2i(720,720),"square"],[Vector2i(960,600),"landscape"]]:
		root.size=entry[0]
		hud.reflow();compass.reflow()
		hud.set_threat(false);compass.refresh()
		var text:String=compass.label.text
		var span:float=compass.TYPE.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,compass.TYPE_SIZE).x
		check("readable full cargo caption "+entry[1],compass.visible and span<=compass.label.size.x and hud._safe_rect().encloses(compass.get_global_rect()))
		await shot("storehouse-"+entry[1])
		if not field.access.values.large_ui:field.change_accessibility("large_ui")
		for zoom in [1.,2.]:
			field.set_zoom_ratio(zoom)
			hud.reflow();compass.refresh()
			var anchor:=Vector2(floorf(hud.counts_area.end.x-compass.size.x),ceilf(hud.counts_area.end.y+8.))
			var minimum_x:=ceilf(maxf(hud.plate.position.x+hud.plate.size.x,hud.objective.position.x+hud.objective.size.x)+8.)
			var possible:bool=minimum_x<=ceilf(hud.counts_area.end.x-compass.size.x) and maxf(minimum_x,anchor.x)+compass.size.x<=hud._safe_rect().end.x
			anchor.x=maxf(anchor.x,minimum_x)
			check("cargo lane large UI %.1fx "%zoom+entry[1],compass.visible and ((compass.position==anchor) if possible else compass.position.x==roundf(hud._safe_rect().position.x)) and not compass.get_global_rect().intersects(hud.objective.get_global_rect()))
		await shot("storehouse-large-pinch-"+entry[1])
		field.set_zoom_ratio(1.)
		field.change_accessibility("large_ui")
		hud.set_health(6,6)
		hud.set_threat(true)
		hud.set_health(5,6)
		hud.set_threat(true)
		var a:Rect2=hud.threat_chip.get_global_rect()
		var b:Rect2=hud.damage_text.get_global_rect()
		check("simultaneous visible accessible alerts "+entry[1],hud.threat_text.visible and hud.damage_text.visible and hud.threat_text.accessibility_name=="Wolves nearby" and hud.damage_text.accessibility_name=="1 damage received" and not a.intersects(b) and not a.intersects(hud.objective.get_global_rect()) and not b.intersects(hud.objective.get_global_rect()))
		hud.set_health(3,6)
		check("second hit keeps threat "+entry[1],hud.threat_chip.visible and hud.damage_text.accessibility_name=="2 damage received")
		records[entry[1]]={"threat_rect":str(a),"damage_rect":str(b),"screen":str(root.size)}
		await shot("threat-damage-"+entry[1])
	# The Fold portrait rail is too narrow for the tracked name at Large UI size.
	root.size=Vector2i(1968,2184)
	if not field.access.values.large_ui:field.change_accessibility("large_ui")
	await process_frame
	await process_frame
	hud.camp_dock.tracking="depot"
	hud.camp_dock.tracking_name="Storehouse"
	for zoom in [1.,2.]:
		field.set_zoom_ratio(zoom)
		hud.field_status(field.inventory.carried,"Defending")
		hud.set_threat(true)
		hud.reflow()
		compass.refresh()
		var panel:Rect2=compass.get_global_rect()
		var expected:=Vector2(roundf(hud._safe_rect().position.x),roundf(hud.objective.get_global_rect().end.y+8.))
		var rail:float=hud.counts_area.end.x-compass.size.x
		check("Fold7 inner portrait Large %.1fx clears physical contact lane"%zoom,compass.visible and compass.label.text.begins_with("Storehouse") and rail<hud.plate.get_global_rect().end.x+8. and panel.position==expected and not panel.intersects(hud.plate.get_global_rect()) and hud._safe_rect().encloses(panel) and not panel.intersects(hud.objective.get_global_rect()) and not panel.intersects(hud.counts_area))
		records["fold7_inner_large_%.1f"%zoom]={"panel":str(panel),"objective":str(hud.objective.get_global_rect()),"rail_x":rail,"identity":str(hud.plate.get_global_rect()),"canvas":str(root.get_visible_rect().size)}
	# A wider genuine tracked name cannot fit below this rail and retains the left lane.
	hud.camp_dock.tracking_name="Reinforced storage house loading apron"
	compass.refresh()
	check("wide tracked name preserves safe left fallback",compass.visible and compass.position.x==roundf(hud._safe_rect().position.x) and compass.position.y>=hud.objective.get_global_rect().end.y+7.5 and hud._safe_rect().encloses(compass.get_global_rect()))
	print("FIELD_CLARITY ",JSON.stringify({"checks":passed,"observed":records}))
	await Session.drain_field_audio(self,field)
	field.queue_free()
	await process_frame
	quit(0 if not false in passed.values() else 1)
