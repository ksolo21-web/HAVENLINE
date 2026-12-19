extends "res://tests/qa_yard_upgrades.gd"
## The two L15 work receipts dress the cabin. Only the later tower_L2
## receipt changes the shared combat rank.
const Tower = preload("res://field_defense_tower.gd")

func play() -> void:
	var world = chapter_end()
	var base := book.snapshot()
	await _tower(world,base)
	await Session.drain_field_audio(self,world)
	world.queue_free()
	await process_frame
	print("TOWER_FITTINGS checks=",checks," failed=",failed)
	quit(int(failed))

func _tower(world, base: Dictionary) -> void:
	await _stage(world,base,15)
	var panel = world.opening_hud.camp_dock.planning_panel
	var tower = world.defense_tower
	tower.advance(0.016,true)
	var art = tower.art
	var before := book.snapshot()
	var muzzle: Vector3 = art.muzzle_global_position()
	var original: int = art.occluders.size()
	var body: Vector3 = tower.guard.get_child(0).shape.size
	check(tower.tier()==1 and art.fitting_stage==0 and not art.fittings,"L15 starts on the real tier one tower")
	supply("wood",1)
	await _tap_payment(panel)
	check(not art.fittings and not Orders.ledger(book).partial.is_empty(),"partial payment cannot fit a tower")
	for stage in [1,2]:
		await _pay(panel,"tower_tier_2_fittings_step1" if stage==1 else "tower_tier_2_fittings")
		check(art.fitting_stage==stage and art.fittings != null,"stage mounted")
		if failed: return
		var count := 1 if stage==1 else 5
		check(art.fittings.get_child_count()==count and art.fittings.has_node("Trestle"),"braces and paid plates")
		check(art.occluders.size()==original+count and art.occluders.size()==art.faces.size(),"sightline uses visible parts once")
		check(tower.tier()==1 and art.muzzle_global_position().is_equal_approx(muzzle),"same rank and muzzle")
		for piece: MeshInstance3D in art.fittings.get_children():
			var box: AABB = piece.transform * piece.get_aabb()
			var floor_box := Rect2(box.position.x,box.position.z,box.size.x,box.size.z)
			check(Tower.FOOTPRINT.encloses(floor_box) and box.position.y>0 and box.end.y<1.42,"inside original cabin and clear of swivel")
			check(piece.is_visible_in_tree() and piece.get_active_material(0)!=null,"visible finished mesh")
			if piece.name == &"Trestle":
				check(box.end.z < 0.70,"front brace stays behind the door")
			elif piece.name == &"FacadeArmor":
				# Check actual triangles because the plate mesh straddles the doorway.
				var face := piece.mesh.generate_triangle_mesh()
				for x in [-0.32,0.0,0.32]:
					for y in [0.5,0.8,1.1]:
						var a := piece.transform.affine_inverse() * Vector3(x,y,1.0)
						var b := piece.transform.affine_inverse() * Vector3(x,y,0.7)
						check(face.intersect_segment(a,b).is_empty(),"door clear of plates")
			else:
				check(box.end.y < 0.85,"side and back plates end below the windows")
		var at: Vector3 = tower.position
		var anchor: Vector3 = art.fittings.global_position
		tower.position += Vector3.RIGHT
		check(art.fittings.global_position.is_equal_approx(anchor+Vector3.RIGHT),"follows relocated tower")
		tower.position = at
		var saved := book.snapshot()
		check(book.restore(before.duplicate(true)),"unpaid save")
		world._refresh_field()
		check(not art.fittings and art.occluders.size()==original and art.faces.size()==original,"remove fittings and their sightlines")
		check(book.restore(saved),"restore paid stages")
		world._refresh_field()
		var mounted = art.fittings
		world._refresh_field()
		check(art.fitting_stage==stage and mounted==art.fittings and mounted.get_child_count()==count,"repeated refresh does not duplicate work")
	check(tower.guard.get_child(0).shape.size==body,"collision unchanged")
	tower.advance(.016,false)
	check(not art.fittings.is_visible_in_tree(),"no floating fittings on a down tower")
	tower.advance(.016,true)
	tower.advance(1.0,true)
	check(art.fittings.is_visible_in_tree(),"same fittings after repair")
	# A tower created after reload must also see the current work receipts.
	var east := Tower.new()
	world.add_child(east)
	east.setup(world)
	check(east.art.fitting_stage==2 and east.tier()==1,"second site reads both receipts before combat")
	var state := Orders.ledger(book)
	for id in Orders.definition(15).exit_conditions().paid:
		if book.work_owned(id): continue
		check(tower.tier()==1,"no early rank")
		var due := Orders.due(15,state)
		for kind in due: supply(kind,due[kind])
		check(Orders.fund(book,null,id),"paid "+id)
	check(tower.tier()==2 and east.tier()==2 and book.work_owned("tower_L2"),"only paying the separate rank order upgrades both sites")
	check(read(book.snapshot())!=null,"paid tier restores")
	east.queue_free()
	panel.hide()
	await process_frame
