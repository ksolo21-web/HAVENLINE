extends SceneTree
var field
var checks:={}
func _initialize()->void:call_deferred("run")
func run()->void:
	field=load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	current_scene=field
	for i in 8:await physics_frame
	print("DEPLOYED FIELD ",field.actor.position," ",field.resource_rock.global_position," roots=",field.rocks.size()," blocked=",field.persist_blocked," camera=",field.camera.global_position)
	var startup=field.resource_rock
	var all:Array=[startup]
	for rock:Node3D in field.rocks:
		if rock==startup or rock.get_meta("resource_kind")!="stone":continue
		if all.size()<3:all.append(rock)
	for rock:Node3D in all:
		if not is_instance_valid(rock):continue
		await probe(rock)
	field.sound.stop_playback()
	for tick in 12:
		OS.delay_msec(20)
		await process_frame
	field.queue_free()
	await process_frame
	print("DEPLOYED_STONE ",JSON.stringify(checks))
	quit(0)
func feet(at:Vector3)->void:
	field.actor.global_position=at
	field.actor.velocity=Vector3.ZERO
	field.camera.global_position=at+field.camera_follow_offset
	field.camera.force_update_transform()
func probe(rock: Node3D) -> void:
	var at:=rock.global_position
	var identity:String=rock.get_meta("field_source_id")
	var data:={}
	var bound: AABB=rock._mesh.global_transform*rock._mesh.mesh.get_aabb()
	data["bank"]=[str(at),str(bound),str(rock.global_transform.basis.get_scale())]
	var before:int=field.inventory.carried.stone
	var prior:=0
	var results:=[]
	# Normal continuous orbit. After each ordinary approach, wait for up to four
	# revolutions at that surface before trying a second side of the same bank.
	for offset: Vector3 in [Vector3(0,0,-3.55),Vector3(0,0,-3.30),Vector3(0,0,-3.1),Vector3(0,0,-2.75)]:
		feet(at+offset)
		var seen:=[]
		for f in 290:
			await physics_frame
			if not is_instance_valid(rock):break
			if rock.strikes!=prior:
				seen.append([f,rock.strikes,rock.phase])
				prior=rock.strikes
			if rock.phase=="mined":break
		if not is_instance_valid(rock):
			results.append({"offset":str(offset),"unloaded":true})
			break
		results.append({"offset":str(offset),"feet":str(field.actor.global_position),"phase":rock.phase,"hits":seen,"reachable":field.reachable(rock),"low_orbit":field.character_kit.axe_ground_pass,"surface_label":field.context.feedback(field),"turn":field.character_kit.turn_id,"radius":field.character_kit.maximum_radius(),"hp":field.player_hp})
		if rock.phase=="mined":break
	data["approaches"]=results
	var ids:=[]
	for token:String in field.drops:
		var d=field.drops[token]
		if d.kind=="stone" and d.from.distance_to(at)<1.0:ids.append(token)
	data["physical_drops"]=ids
	data["landing_distances_at_release"]=ids.map(func(token):return field.drops[token].at.distance_to(field.actor.position))
	if not ids.is_empty():
		for f in 80:await physics_frame
		data["stayed_at_working_face_after_scatter"]=int(field.inventory.carried.stone)-before
		data["scatter_distances"]=ids.filter(func(token):return field.drops.has(token)).map(func(token):return field.drops[token].at.distance_to(field.actor.position))
		feet(at)
		for f in 50:await physics_frame
	if not ids.is_empty():
		feet(at+Vector3(6.1,0.,0.))
		for elapsed in range(131,311):
			await physics_frame
			if rock.phase=="seated":
				data["regrowth_ticks_after_break"]=elapsed
				break
	data["delta_pack"]=int(field.inventory.carried.stone)-before
	data["ids_received"]=ids.filter(func(token):return field.inventory.collected.has(token))
	checks[identity]=data
	print("STONE_SITE ",JSON.stringify({identity:data}))
