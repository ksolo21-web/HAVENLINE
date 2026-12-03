extends "res://tests/qa_w1_l01_to_l10_chain.gd"

func check(ok: bool, label: String) -> bool:
	print("L11_ENERGY_CHECK ", JSON.stringify({"label":label,"passed":ok}))
	return require(ok,label)

func count_raw(kind: String) -> int:
	return int(game.inventory.carried[kind])+int(game.inventory.stored[kind])

func run() -> void:
	level=11
	var args=OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with(Store.Profile.FLAG): directory=arg.trim_prefix(Store.Profile.FLAG)
	var guard:=Store.Profile.new()
	if not guard.configure(args): quit(2); return
	await process_frame
	await enter_field()
	await physics_frame
	var continued: bool = "--energy-cold" in args
	var book=game.inventory
	check(book.settlement.level==11 and not game.persist_blocked,"earned save loads as Level 11 without recovery")
	check(not game.snow_truck.owned() and not game.snow_truck.mounted,"no owned or mounted truck")
	check(not book.paid.keys().any(func(k):return "smokehouse" in k) and not game.carry.receivers.keys().any(func(k):return "smokehouse" in k),"smokehouse tender is absent from this Levels 1–10 candidate")
	if continued:
		check(int(book.stored.fuel)==1 and int(book.stored.crude_oil)==0,"separate process restores exactly one refined fuel")
		check(int(book.stored.coal)==9 and count_raw("coal")==9,"separate process restores banked coal")
		check(int(book.settlement.refinery.batches)==1,"separate process restores one refinery receipt")
	else:
		check(count_raw("coal")==0 and count_raw("crude_oil")==0 and count_raw("fuel")==0,"unmodified earned save has zero starting energy")
		check(game.depot.house.tier>0,"earned storehouse refinery is available")
		var well=game.fuel_salvage
		var before:int=well.supply
		var paid_before:Dictionary=book.paid.duplicate(true)
		var found:=false
		for direction in 24:
			if found: break
			for r in [1.1,1.25,1.4,1.55]:
				var angle:float=TAU*direction/24.0
				var offset: Vector3 =float(r)*Vector3(sin(angle),0,cos(angle))
				place(well.global_position+offset)
				game.actor.rotation.y=atan2(-offset.x,-offset.z)
				game.actor.force_update_transform()
				await physics_frame
				if well.working_face(game.actor.global_position).is_finite():
					game.context.tick(game,DT)
					if game.context.selected()!=well.ID: continue
					for tick in 50:
						well.advance(DT)
						if well.supply<before:
							found=true
							break
				if found:break
		check(found and well.supply==before-1,"native contextual pry contact extracts one crude")
		gather_drops("crude_oil")
		check(int(book.carried.crude_oil)==1,"native pickup puts one crude in the pack")
		var source:Node3D
		var bank: Dictionary={}
		var shortest:=INF
		var landscape=game.world_landscape
		for z in range(-7,8):
			for x in range(-7,8):
				for row:Dictionary in landscape.describe_chunk(Vector2i(x,z)):
					if row.kind!="coal" or row.position.length()>=shortest:continue
					bank=row
					shortest=row.position.length()
		check(not bank.is_empty() and shortest>=128.0,"seeded campaign geography has a coal bank beyond 128 m")
		if bank.is_empty():quit(1); return
		var start_at: Vector3 = bank.position+Vector3.RIGHT*1.5
		place(start_at)
		landscape._update_neighborhood()
		await physics_frame
		print("L11_COAL_SOURCE ", JSON.stringify({"id":bank.id,"x":bank.position.x,"z":bank.position.z,"distance_from_origin":shortest}))
		for node in game.rocks:
			if node.get_meta("field_source_id","")==bank.id:
				source=node
				break
		if not check(is_instance_valid(source),"coal source loaded"): 
			quit(1); return
		var feet:=source.global_position+Vector3.RIGHT*1.5
		feet.y=0.0
		place(feet)
		for hit in 3:
			if not check(game._verified_resource_contact(source,feet,source.global_position+Vector3.UP*.9),"native coal depletion contact "+str(hit+1)): break
			if not is_instance_valid(source) or source.is_queued_for_deletion(): break
			for tick in (ceili(source.CONTACT_COOLDOWN/DT)+1):source.advance(DT)
		gather_drops("coal")
		var coal:=int(book.carried.coal)
		check(coal==9,"native drop pickup yields exactly nine coal")
		place(game.depot.apron.global_position)
		for tick in 250:
			game._step_receivers()
			game.carry.advance(DT)
			if int(book.stored.crude_oil)==1 and int(book.stored.coal)==coal:break
		check(int(book.carried.crude_oil)==0 and int(book.stored.crude_oil)==1 and int(book.stored.coal)==coal,"native storehouse parcel landings bank both materials")
		for tick in 120:game.depot.advance_refinery(DT)
		check(int(book.stored.crude_oil)==0 and int(book.stored.fuel)==1 and int(book.settlement.refinery.batches)==1,"one batch converts the earned crude to one fuel")
		check(paid_before==book.paid,"energy gathering never alters earned purchase receipts")
		game.flush_saves()
		check(not game.persist_blocked and disk_state().stored.fuel==1,"native journal includes the refined fuel")
	var summary={"coal":book.stored.coal,"crude_oil":book.stored.crude_oil,"fuel":book.stored.fuel,"real_smokehouse_tested":false,"cold":continued,"failures":failures}
	print("L11_ENERGY_RESULT ", JSON.stringify(summary))
	var held_surfaces: Array[Resource] = []
	for geom: MeshInstance3D in game.find_children("*","MeshInstance3D",true,false):
		if geom.mesh == null:continue
		held_surfaces.append(geom.mesh)
		for i in geom.mesh.get_surface_count():
			var material := geom.get_active_material(i)
			if material:held_surfaces.append(material)
	await Session.drain_field_audio(self,game)
	game.queue_free()
	for i in 4:await process_frame
	quit(0 if failures.is_empty() else 1)
