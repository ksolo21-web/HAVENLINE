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
	var book=game.inventory
	var continued:bool="--coal-cold" in args
	var paid_before:Dictionary=book.paid.duplicate(true)
	check(book.settlement.level==11 and not game.persist_blocked,"earned save opens at Level 11")
	check(not game.snow_truck.owned() and not game.snow_truck.mounted,"no truck owned or used")
	if continued:
		check(int(book.stored.coal)==27 and int(book.carried.coal)==0,"cold reopen keeps exactly 27 coal")
	else:
		check(count_raw("coal")==0,"no coal before the three harvests")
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

		for cycle in 3:
			place(feet)
			await physics_frame
			for hit in 3:
				if not check(game._verified_resource_contact(source,feet,source.global_position+Vector3.UP*.9),"native contact %d in pass %d"%[hit+1,cycle+1]):break
				for tick in (ceili(source.CONTACT_COOLDOWN/DT)+1):source.advance(DT)
			gather_drops("coal")
			check(int(book.carried.coal)==9*(cycle+1),"one backpack gains nine coal in pass "+str(cycle+1))
			check(is_equal_approx(game.lifecycle.cooling.get(bank.id,-1.0),5.0),"coal bank starts five-second refill")
			if cycle<2:
				game.lifecycle.advance(4.99)
				check(game.lifecycle.cooling.has(bank.id),"coal bank remains unavailable before five seconds")
				game.lifecycle.advance(0.01)
				check(not game.lifecycle.cooling.has(bank.id),"same bank becomes available at five seconds")
		place(game.depot.apron.global_position)
		for tick in 1200:
			game._step_receivers()
			game.carry.advance(DT)
			if int(book.stored.coal)==27:break
		check(int(book.stored.coal)==27 and int(book.carried.coal)==0,"one unload lands 27 coal in the storehouse")
		game.flush_saves()
		check(not game.persist_blocked and disk_state().stored.coal==27,"native journal accepts full coal quantity")
	check(paid_before==book.paid,"coal collection does not alter purchase receipts")
	print("L11_COAL_RESULT ",JSON.stringify({"coal":count_raw("coal"),"cold":continued,"failures":failures}))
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
