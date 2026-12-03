extends "res://tests/qa_w1_l01_to_l10_chain.gd"

func check(ok: bool, label: String) -> bool:
	print("L11_ENERGY_CHECK ", JSON.stringify({"label":label,"passed":ok}))
	return require(ok,label)

func count_raw(kind: String) -> int:
	return int(game.inventory.carried[kind])+int(game.inventory.stored[kind])


func total(kind: String) -> int:
	return count_raw(kind)

func extract_one(well) -> bool:
	var before: int=well.supply
	for direction in 24:
		for r in [1.1,1.25,1.4,1.55]:
			var angle:float=TAU*direction/24.0
			var offset:Vector3=float(r)*Vector3(sin(angle),0,cos(angle))
			place(well.global_position+offset)
			game.actor.rotation.y=atan2(-offset.x,-offset.z)
			game.actor.force_update_transform()
			await physics_frame
			if not well.working_face(game.actor.global_position).is_finite(): continue
			game.context.tick(game,DT)
			if game.context.selected()!=well.ID: continue
			for tick in 50:
				well.advance(DT)
				if well.supply != before:
					gather_drops("crude_oil")
					return well.supply==before-1
	return false

func bank_refine(goal: int) -> void:
	var book=game.inventory
	place(game.depot.apron.global_position)
	for tick in 900:
		game._step_receivers()
		game.carry.advance(DT)
		if int(book.carried.crude_oil)==0: break
	check(int(book.carried.crude_oil)==0,"all pickups land in the native storehouse")
	for tick in 2400:
		game.depot.advance_refinery(DT)
		if int(book.stored.fuel)==goal: break
	check(total("fuel")==goal and total("crude_oil")==0 and int(book.settlement.refinery.batches)==goal,"exact one-to-one refinery conversion: "+str(goal))

func run() -> void:
	level=11
	var args=OS.get_cmdline_user_args()
	var guard:=Store.Profile.new()
	if not guard.configure(args): quit(2); return
	await process_frame
	await enter_field()
	await physics_frame
	var well=game.fuel_salvage
	var book=game.inventory
	var paid_before:Dictionary=book.paid.duplicate(true)
	var mode: String=args[-1]
	check(book.settlement.level==11 and not game.persist_blocked,"earned Level 11 slot loads")
	check(not game.snow_truck.owned() and not game.snow_truck.mounted,"no owned or mounted truck")
	if mode=="--final":
		check(total("fuel")==17 and total("crude_oil")==0 and int(book.settlement.refinery.batches)==17,"third process cold-verifies exactly 17 fuel")
		check(well.supply==3 and well.return_left==0,"third process cold-verifies three crude still in well")
	else:
		var start:=0
		var goal:=10
		if mode=="--resume":
			start=10
			goal=17
			check(total("fuel")==10 and well.supply==0 and is_equal_approx(well.return_left,60.0),"second process restores empty well with 60 seconds remaining and ten banked fuel")
			well.advance(59.0)
			check(well.supply==0 and is_equal_approx(well.return_left,1.0),"well stays empty until the last second")
			well.advance(1.0)
			check(well.supply==10 and well.return_left==0.0,"well refills to ten at the exact timer boundary")
		else:
			check(total("fuel")==0 and total("crude_oil")==0 and well.supply==10 and well.return_left==0.0,"earned save begins with no fuel or crude and a full well")
		for i in range(start+1,goal+1):
			if not check(await extract_one(well),"native pry contact and pickup "+str(i)): break
			check(total("crude_oil")==i-start,"exact credited crude count after pickup "+str(i))
		if start==0:
			check(well.supply==0 and is_equal_approx(well.return_left,90.0),"tenth extraction starts the 90-second refill")
			well.advance(30.0)
			check(well.supply==0 and not well.working_face(game.actor.global_position).is_finite(),"empty well cannot offer another pry contact")
		await bank_refine(goal)
		game._checkpoint_lifecycle()
		game.flush_saves()
		check(not game.persist_blocked and int(disk_state().stored.fuel)==goal,"native journal commits the full refinery output")
	check(paid_before==book.paid,"no tenders or purchase receipts changed")
	print("L11_WELL_RESULT ", JSON.stringify({"mode":mode,"fuel":total("fuel"),"crude":total("crude_oil"),"stock":well.supply,"return_seconds":well.return_left,"failures":failures}))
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
