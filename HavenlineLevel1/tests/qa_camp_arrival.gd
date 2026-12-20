extends "res://tests/qa_field_navigation.gd"
## Exercise the inward and outward thresholds with the actual touch joystick.
## Production per-trip inventory accounting is covered separately by the earned routes.

var crossing_frames: Array[Dictionary] = []

func record_crossing(index_: int, entering: bool, before_feet: Vector3, before_orbit: bool) -> void:
	var hud=field.opening_hud
	var feet:Vector3=field.actor.global_position
	var row={"gate":str(field.gates[index_].gate_id),"direction":"in" if entering else "out",
		"tick":Engine.get_physics_frames(),"before_xz":[before_feet.x,before_feet.z],"after_xz":[feet.x,feet.z],
		"before_orbit":before_orbit,"after_orbit":field.character_kit.active,"entry_text":hud.chapter.text,
		"leaf_angle":field.gates[index_].angle}
	crossing_frames.append(row)
	var directory:=OS.get_environment("HAVENLINE_GATE_PICTURES")
	if directory.is_empty() or DisplayServer.get_name()=="headless":return
	RenderingServer.force_draw(false,0.)
	var picture:=root.get_texture().get_image()
	if picture:picture.save_jpg(directory.path_join("%s-%s.jpg"%[row.gate,row.direction]),.97)

func crossing(index_: int) -> void:
	var gate: Node3D = field.gates[index_]
	var outer := gate.global_basis.z.normalized()
	var hud=field.opening_hud
	place(gate.global_position+outer*3.)
	for frame in 4:await physics_frame
	var before:bool=field.field_env.is_inside_camp(field.actor.global_position)
	var readable:=true
	for entering:bool in [true,false]:
		var crossed:=false
		var before_orbit:=false
		var after_orbit:=false
		var goal:Vector3=gate.global_position+outer*(-1.1 if entering else 2.2)
		for frame in 180:
			var feet:Vector3=field.actor.global_position
			var d:=camera.unproject_position(goal)-camera.unproject_position(feet)
			steer(d.normalized())
			before_orbit=field.character_kit.active
			await physics_frame
			var inside:bool=field.field_env.is_inside_camp(field.actor.global_position)
			if inside!=before:
				crossed=inside==entering
				after_orbit=field.character_kit.active
				record_crossing(index_,entering,feet,before_orbit)
				before=inside
				if entering:
					readable=readable and hud.chapter.text=="IN CAMP" and hud.chapter.accessibility_name=="Entered camp" and hud.chapter.accessibility_live==AccessibilityServer.LIVE_POLITE
				else:
					readable=readable and hud.chapter.text=="HAVENLINE"
				break
		verify("gate %d %s actual threshold and open leaf"%[index_,"entry" if entering else "exit"],crossed and gate.angle>.8)
		verify("gate %d %s orbit changes with sanctuary on the crossing tick"%[index_,"entry" if entering else "exit"],before_orbit==entering and after_orbit!=entering)
		# Continue walking through the threshold before reversing through the same leaf.
		for frame in 10:await physics_frame
	steer(Vector2.ZERO)
	verify("gate %d visible accessible entry clears immediately on exit"%index_,readable)

func optional_choice()->void:
	var dock=field.opening_hud.camp_dock
	for id:String in ["expansion_1","storage_wood"]:
		for kind:String in field.inventory.costs[id]:
			for i in int(field.inventory.costs[id][kind]):
				field.inventory.collect("arrival-fixture-"+id+"-"+kind+str(i),kind)
				field.inventory.payment(id,kind,false)
		field._finish_purchase(id)
	field.depot.refresh(true)
	place(field.gates[0].global_position+Vector3.BACK*3.)
	field.carry.sync(false)
	# vc26 (Kaleb): the storehouse stores every resource from the beginning, so a
	# pack holding only metal ore can be returned to its open mineral bay.
	verify("an empty pack does not offer a return",not compass.can_offer_cargo_choice())
	field.inventory.collect("arrival-held-metal","metal")
	field.carry.sync(false)
	verify("held metal ore in an open mineral bay gives the option",compass.can_offer_cargo_choice())
	field.inventory.collect("arrival-held-wood","wood")
	field.carry.sync(false)
	verify("actual held wood and a reachable wood bay give the option",compass.can_offer_cargo_choice())
	dock.toggle("Pack")
	verify("Pack presents the choice below balances with identical accessible text",dock.subtitle.text.contains(compass.CARGO_CHOICE) and dock.subtitle.accessibility_name==dock.subtitle.text)
	dock.dismiss()
	verify("closing Pack leaves a temporary, touch-through and polite optional hint",field.opening_hud.event_caption.visible and field.opening_hud.event_caption.accessibility_name==compass.CARGO_CHOICE and field.opening_hud.event_caption.text=="Gather more or store cargo" and field.opening_hud.event_caption.accessibility_live==AccessibilityServer.LIVE_POLITE and field.opening_hud.event_caption.mouse_filter==Control.MOUSE_FILTER_IGNORE)
	verify("optional choice remains within the existing opaque objective footprint",field.opening_hud.objective.get_global_rect().encloses(field.opening_hud.event_caption.get_global_rect()))
	# A changed warning can move the objective between ordinary navigation updates.
	# Begin with the stale card origin to exercise synchronous placement before redraw.
	compass.position=field.opening_hud.objective.position
	field.opening_hud.set_threat(true,true)
	verify("the first attack warning places the compass outside the updated objective before the next frame",not compass.get_global_rect().intersects(field.opening_hud.objective.get_global_rect()))
	verify("existing threat rail distinguishes a current attack",field.opening_hud.threat_text.text=="Wolf attacking" and field.opening_hud.threat_text.accessibility_name=="Wolf attacking" and field.opening_hud.threat_text.accessibility_live==AccessibilityServer.LIVE_ASSERTIVE)
	field.opening_hud.set_threat(true)
	verify("ordinary danger after a bite restores nearby text",field.opening_hud.threat_text.text=="Wolves nearby")
	compass.refresh()
	verify("threat suppresses both cargo choices without clearing the gate route",not compass.can_offer_cargo_choice() and not field.opening_hud.event_caption.visible and compass.visible)
	field.opening_hud.set_threat(false)
	var available: Array = field.gates.filter(func(gate): return gate.active)
	for gate in available:gate.set_earned(false)
	verify("absent passable entrances suppress the new return choice",not compass.can_offer_cargo_choice())
	for gate in available:gate.set_earned(true)
	place(field.depot.apron.global_position)
	verify("already inside or loading does not offer a field return",not compass.can_offer_cargo_choice())

func landed_feedback()->void:
	var hud=field.opening_hud
	var carry=field.carry
	var depot=field.depot
	# These real flight APIs exercise pending and credited states with a single disposable token.
	place(field.gates[0].global_position+Vector3.BACK*3.)
	compass.show_cargo_choice()
	var accepted:bool=carry.pickup("arrival-physical-crude","crude_oil",field.actor.global_position+Vector3.UP*.1)
	verify("launching an earned can does not claim that it landed",accepted and hud.pack_notice.text!="Pack +1 crude oil")
	carry.advance(1.)
	verify("a landed crude oil can reports one in the pack",hud.pack_notice.visible and hud.pack_notice.text=="Pack +1 crude oil" and hud.pack_notice.accessibility_name=="Pack +1 crude oil")
	verify("the pack notice does not replace the level header",hud.chapter_detail.text.begins_with("Camp") and not hud.chapter_detail.get_global_rect().intersects(hud.pack_notice.get_global_rect()))
	verify("pickup receipt and optional choice occupy their separate existing surfaces",hud.chapter_detail.is_visible_in_tree() and hud.plate.get_global_rect().encloses(hud.chapter_detail.get_global_rect()) and hud.event_caption.is_visible_in_tree() and hud.objective.get_global_rect().encloses(hud.event_caption.get_global_rect()))
	place(depot.apron.global_position)
	depot.step(field.actor.global_position,carry.STOCK)
	var began:=false
	var partial:=false
	var early_done:=false
	for i in 180:
		carry.advance(1./60.)
		depot.step(field.actor.global_position,carry.STOCK)
		var hint:String=depot.delivery_feedback()
		if hint.begins_with("Unloading"):began=true
		if (field.inventory.carried.wood>0 or field.inventory.carried.crude_oil>0) and hint.begins_with("Unloading ·"):partial=true
		if (field.inventory.carried.wood>0 or field.inventory.carried.crude_oil>0) and hint.begins_with("Delivered"):early_done=true
	var final:String=depot.delivery_feedback()
	var depot_pos:Vector3=depot.apron.global_position
	verify("a pending store visit announces unloading and only landed types",began and partial and not early_done)
	verify("the settled raw receipt names exact wood, metal ore and crude oil deltas",final.begins_with("Delivered") and final.contains("10 wood") and final.contains("10 metal ore") and final.contains("1 crude oil"))
	place(field.gates[0].global_position+Vector3.BACK*3.)
	depot.step(field.actor.global_position,"")
	verify("leaving the store clears the previous delivery confirmation",depot.delivery_feedback().is_empty())
	place(depot_pos)
	field.inventory.collect("arrival-interrupted-wood","wood")
	carry.sync(false)
	var wood_anchor:Node3D=carry.storage_anchors.wood
	carry.storage_anchors.erase("wood")
	depot.step(depot_pos,carry.STOCK)
	verify("missing receiver cannot report an unloading operation",depot.delivery_feedback().is_empty())
	carry.storage_anchors.wood=wood_anchor
	depot.step(depot_pos,carry.STOCK)
	var sent:bool=carry.flights.any(func(f):return f.to==carry.STOCK)
	place(field.gates[0].global_position+Vector3.BACK*3.)
	depot.step(field.actor.global_position,"")
	place(depot_pos)
	depot.step(depot_pos,carry.STOCK)
	carry.advance(1.)
	verify("an older flight settles on its shelf after re-entry without a second visit receipt",sent and field.inventory.stored.wood==2 and depot.delivery_feedback().is_empty())
	depot.advance_refinery(field.inventory.Settlement.REFINERY_SECONDS)
	verify("the received crude oil finishes refining before the next receipt",field.inventory.stored.crude_oil==0 and field.inventory.stored.fuel==1)
	var exchange=field.settlement_loop.exchange
	exchange.stored_receipt="Stored · 2 planks"
	exchange.stored_notice_left=1.
	field._refresh_hud_field(false)
	verify("a processed-only receipt remains independent of the previous raw stop",hud.objective_activity.text==exchange.stored_receipt and hud.objective_activity.accessibility_name==exchange.stored_receipt)


func run()->void:
	if Session.isolated(self,"res://tests/qa_camp_arrival.gd"):return
	field=load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	for frame in 8:await physics_frame
	camera=field.camera
	compass=field.opening_hud.get_node("HomeCompass")
	origin=root.get_visible_rect().size*Vector2(.17,.68)
	for wolf in field.enemies.duplicate():field.encounters._remove(wolf)
	field.encounters.remaining=600.
	verify("unpaid spawn and empty pack have no arrival or return prompt",field.opening_hud.chapter.text=="HAVENLINE" and not compass.can_offer_cargo_choice())
	for i in int(field.inventory.costs.center_hearth.wood):
		field.inventory.collect("arrival-fixture-"+str(i),"wood")
		field.inventory.payment("center_hearth","wood",false)
	field._finish_purchase("center_hearth")
	field._apply_hearth(true,false)
	field.reveal_countdown=-1.
	place(Vector3.ZERO)
	for frame in 12:await physics_frame
	verify("paid spawn, placement or stationary perimeter change does not announce entry",field.opening_hud.chapter.text=="HAVENLINE")
	for index_ in [0,2]:await crossing(index_)
	verify("camp without an earned storehouse never promises unloading",not compass.can_offer_cargo_choice())
	optional_choice()
	landed_feedback()
	print("CAMP_THRESHOLDS ",JSON.stringify(crossing_frames))
	print("CAMP_ARRIVAL ",JSON.stringify(checks))
	await Session.drain_field_audio(self,field)
	field.queue_free()
	await process_frame
	quit(1 if false in checks.values() else 0)
