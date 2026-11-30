extends "res://tests/qa_t11_reinforced_door_view.gd"
## QA-only closed shell: demonstrates collision feasibility, not an entering door.
var measured := {}

func sweep(start: Vector2, finish: Vector2) -> Dictionary:
	var act: CharacterBody3D = field.actor
	var t := act.global_transform
	t.origin = Vector3(start.x, act.global_position.y, start.y)
	var d := finish - start
	var collision := KinematicCollision3D.new()
	var hit := act.test_move(t, Vector3(d.x, 0., d.y), collision, act.safe_margin)
	if not hit: return {"hit": false}
	var collider := collision.get_collider()
	return {"hit": true, "collider": str(collider.name) if collider is Node else str(collider), "travel": collision.get_travel().length()}

func read_frame(zoom:float,save:bool) -> void:
	await super(zoom,save)
	if selected_kind != "candidate" or zoom != 2.: return
	var site := selected_site
	var outcomes := [
		["closed_leaf_center", site + Vector2(0.,2.02), site + Vector2(0.,.55), true],
		["closed_leaf_left", site + Vector2(-.36,2.02), site + Vector2(-.36,.55), true],
		["closed_leaf_right", site + Vector2(.36,2.02), site + Vector2(.36,.55), true],
		["front_tread_approach", site + Vector2(0.,2.15), site + Vector2(0.,1.91), false],
		["lateral_tread_bypass", site + Vector2(-1.30,2.21), site + Vector2(.55,2.21), false],
	]
	var hull := StaticBody3D.new()
	hull.name = "QAClosedShelterHull"
	hull.collision_layer = 1
	hull.collision_mask = 0
	# Rectangular building shell only; keep the exterior stone tread outside.
	var volume := BoxShape3D.new()
	volume.size = Vector3(2.78, 1.7, 2.54)
	var collider := CollisionShape3D.new()
	collider.shape = volume
	hull.add_child(collider)
	field.add_child(hull)
	hull.global_position = Vector3(site.x,.85,site.y)
	hull.collision_layer = 0
	for i in 4: await physics_frame
	for row: Array in outcomes:
		measured[row[0]] = {"without_hull": sweep(row[1],row[2]), "expected_blocked": row[3]}
	hull.collision_layer = 1
	for i in 4: await physics_frame
	for row: Array in outcomes:
		var hit := sweep(row[1], row[2])
		measured[row[0]]["with_hull"] = hit
		var base: Dictionary = measured[row[0]].without_hull
		verify("closed-shell %s clear in art-only fixture"%row[0], not base.hit)
		verify("closed-shell %s exact physical result"%row[0], (hit.hit and hit.get("collider") == hull.name and hit.travel > .05) if row[3] else not hit.hit)
	await check_touch_routes(hull,site)
	hull.queue_free()
	for i in 4: await physics_frame
	var released := sweep(outcomes[0][1],outcomes[0][2])
	verify("closed-shell preview removal restores clear route",not released.hit)
	print("T11_CLOSED_SHELL_PHYSICS "+JSON.stringify({"sweeps":measured,"removed":released,"hull_m":str(volume.size),"actor_mask":field.actor.collision_mask,"site_xz":str(site)}))

func tick_many(count:int) -> void:
	for i in count: await physics_frame

func native_touch(id:int,pt:Vector2,down:bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index=id
	event.position=pt
	event.pressed=down
	field._input(event)

func drive_shell(destination:Vector2, limit:int, snap:float=.085) -> Dictionary:
	var body: CharacterBody3D = field.actor
	var anchor := root.get_visible_rect().size * Vector2(.65,.65)
	var id := 33
	var drag := InputEventScreenDrag.new()
	drag.index=id
	var start := body.global_position
	var contacts := {}
	var closest := INF
	var used := 0
	native_touch(id,anchor,true)
	var owned: bool = field.touch_id==id
	for i in limit:
		var gap := Vector3(destination.x,body.global_position.y,destination.y) - body.global_position
		closest=minf(gap.length(),closest)
		if gap.length()<snap: break
		var right: Vector3 = field.camera.global_basis.x
		var near := right.cross(Vector3.UP)
		var screen := Vector2(gap.dot(right),gap.dot(near)).normalized()
		drag.position=anchor+screen*78.
		field._input(drag)
		await physics_frame
		used+=1
		for j in body.get_slide_collision_count():
			var hit := body.get_slide_collision(j)
			var obstacle := hit.get_collider()
			if obstacle is Node:
				var name: String = str(obstacle.name)
				contacts[name]=int(contacts.get(name,0))+1
	var end := body.global_position
	closest=minf(closest,Vector2(end.x,end.z).distance_to(destination))
	native_touch(id,anchor,false)
	await tick_many(12)
	var stopped := body.global_position
	await tick_many(6)
	return {"start":str(start),"end":str(end),"settled":str(stopped),"end_z":end.z,"distance":start.distance_to(end),"closest":closest,"ticks":used,"held":owned,"released":field.touch_id==-1,"settling_drift":end.distance_to(stopped),"stable":stopped.distance_to(body.global_position)<.035,"contacts":contacts}

func check_touch_routes(hull:StaticBody3D,site:Vector2) -> void:
	var body: CharacterBody3D = field.actor
	var saved := body.global_transform
	var old_block: bool = field.persist_blocked
	# Exercise real field movement and input but suppress unrelated settlement
	# writes while the QA-only collider is inserted into the disposable camp.
	field.persist_blocked=true
	field.set_physics_process(true)
	var start := site+Vector2(0.,2.10)
	var closed := site+Vector2(0.,.61)
	body.global_position=Vector3(start.x,saved.origin.y,start.y)
	await tick_many(4)
	var closed_run := await drive_shell(closed,40)
	var left := site+Vector2(-1.3,2.21)
	var tread := site+Vector2(0.,2.21)
	var emerged := await drive_shell(site+Vector2(-.05,2.43),26,.28)
	var bypass := await drive_shell(left,42,.28)
	var back := await drive_shell(tread,42,.30)
	hull.collision_layer=0
	await tick_many(4)
	var art_run := await drive_shell(closed,44)
	field.set_physics_process(false)
	field.clear_touch()
	body.global_transform=saved
	body.velocity=Vector3.ZERO
	field.persist_blocked=old_block
	hull.collision_layer=1
	await tick_many(4)
	var all: Array[Dictionary] = [closed_run,emerged,bypass,back,art_run]
	verify("touch movement owned release and no lasting drift on all legs",all.all(func(row:Dictionary):return row.held and row.released and row.stable))
	verify("touch walk hits the QA shell before crossing visibly closed door",closed_run.contacts.has(str(hull.name)) and closed_run.closest>.70 and closed_run.distance>.20)
	verify("touch walking reverses off the obstruction",emerged.end_z > site.y+1.99 and emerged.distance>.35)
	verify("touch walk bypasses outer tread in both directions",bypass.closest<.31 and back.closest<.31 and not bypass.contacts.has(str(hull.name)) and not back.contacts.has(str(hull.name)))
	verify("same native touch crosses art-only boundary if hull disabled",art_run.closest<.09 and art_run.distance>1.20 and not art_run.contacts.has(str(hull.name)))
	print("T11_CLOSED_SHELL_TOUCH "+JSON.stringify({"closed":closed_run,"emergence":emerged,"bypass":bypass,"return":back,"art_only":art_run,"scope":"QA-only touch input and native movement in a staged paid camp; unrelated writes inhibited"}))
