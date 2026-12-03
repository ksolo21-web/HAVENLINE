extends "res://tests/field_route.gd"

const Scene=preload("res://field_opening.tscn")
const Session=preload("res://tests/lifecycle_test_profile.gd")
const EXPECTED := {"wood":3,"stone":6}
var movie := OS.get_environment("T08_PORT") != ""
var socket := StreamPeerTCP.new()
var frame := 0
var report := {}
var checks := {}

func verify(label: String, outcome: bool) -> void:
	checks[label]=outcome
	if not outcome: push_error(label)

func frame_sample() -> void:
	await physics_frame
	await process_frame
	if movie and frame%2==0:
		RenderingServer.force_draw(false,1./60.)
		var image_: Image = root.get_texture().get_image()
		image_.convert(Image.FORMAT_RGB8)
		if socket.put_data(image_.get_data())!=OK: verify("recording accepted rendered frames",false)
	frame+=1

func open_site(near: Vector2) -> Vector2:
	var best := near
	var distance := INF
	var seed: Vector2i = field.world_landscape.chunk_for(Vector3(near.x,0,near.y))
	var streamed: Array = []
	for x in range(-1,2):
		for z in range(-1,2):
			streamed.append_array(field.world_landscape.describe_chunk(seed+Vector2i(x,z)))
	for x in range(-7,8):
		for z in range(-7,8):
			var at := near+Vector2(x,z)*1.6
			if at.distance_squared_to(near)>=distance or field.river.reserves(at,3.): continue
			if not field.field_env.travel_clear(Vector3(at.x,0.,at.y),Vector3(at.x+3.,0.,at.y),.3): continue
			var crowded: bool = field.forest.records.any(func(row):
				var p: Vector3 = row.transform.origin
				return Vector2(p.x,p.z).distance_to(at+Vector2(1,0))<3.8)
			if crowded or streamed.any(func(row):
				var p: Vector3 = row.position
				return Vector2(p.x,p.z).distance_to(at+Vector2(1,0))<3.8): continue
			var close: bool = (field.trees+field.rocks).any(func(site):
				var p: Vector3 = site.global_position
				return Vector2(p.x,p.z).distance_to(at+Vector2(1,0))<3.8)
			if close: continue
			best=at
			distance=at.distance_squared_to(near)
	return best

func play_case(kind: String, center: Vector2) -> void:
	center=open_site(center)
	var id: String="t09-play-"+kind
	var source: Node3D=field.add_resource_source(id,kind,center)
	var here:=Vector3(center.x,0.,center.y)
	field.actor.global_position=here+Vector3.RIGHT*2.85
	field.actor.reset_physics_interpolation()
	camera.global_position=field.actor.global_position+field.camera_follow_offset
	camera.reset_physics_interpolation()
	field.character_kit.rest()
	var first:=frame
	var depleted:=-1
	var earned:=-1
	var events_start: int=field.events.size()
	var contact_start: int=field.contacts.size()
	var initial: int=field.inventory.carried[kind]
	var last_path := {}
	var target := here+Vector3.RIGHT*1.09
	var stopped_at_source := false
	for i in 440:
		if not field.is_source_available(id) and depleted<0: depleted=frame
		if depleted<0:
			if field.actor.position.distance_to(target)<.26: stopped_at_source=true
			if stopped_at_source:
				steer(Vector2.ZERO)
			else:
				move_to([target.x,target.z],.21)
		elif int(field.inventory.carried[kind])-initial < EXPECTED[kind]:
			var gap := INF
			var nearest := Vector3.INF
			for item: Dictionary in field.drops.values():
				if item.kind!=kind or item.at.distance_to(here)>3.8: continue
				var distance: float=field.actor.position.distance_to(item.at)
				if distance<gap:
					gap=distance
					nearest=item.at
			if nearest.is_finite():
				move_to([nearest.x,nearest.z],.08)
			else:
				steer(Vector2.ZERO)
		else:
			steer(Vector2.ZERO)
			if earned<0: earned=frame
		await frame_sample()
		for f: Dictionary in field.carry.flights:
			if f.to==field.carry.HAND and f.kind==kind: last_path[f.sequence]=true
		if earned>=0 and frame>=earned+20: break
	steer(Vector2.ZERO)
	var contacts: Array = field.events.slice(events_start).filter(func(row):
		return row.event=="impact_"+kind and Vector2(row.x,row.z).distance_to(center)< (0.35 if kind=="wood" else 1.55))
	var accepted: Array = field.contacts.slice(contact_start).filter(func(row): return row.target==source.name)
	verify(kind+" real touch route depletes the actual source in three contacts",accepted.size()==3 and contacts.size()==3 and depleted>first)
	verify(kind+" all released units reach the player's pack",earned>depleted and field.inventory.carried[kind]-initial==EXPECTED[kind])
	verify(kind+" route displays individual pickup paths",last_path.size()==EXPECTED[kind])
	report[kind]={"center":[center.x,center.y],"first_frame":first,"depleted":depleted,"owned":earned,"end_frame":frame,"impacts":contacts,"pickup_paths":last_path.size()}
	field.unload_resource_source(id)

func retain_view(file: String) -> void:
	await process_frame
	RenderingServer.force_draw(false,1./60.)
	root.get_texture().get_image().save_jpg(OS.get_environment("T08_RECORD").path_join(file),.85)

func zoom_witness() -> void:
	await retain_view("Gameplay-normal.jpg")
	var c:=Vector2(root.get_visible_rect().size)*Vector2(.48,.45)
	field.clear_touch()
	touch(6,c-Vector2(18,0),true)
	touch(7,c+Vector2(18,0),true)
	await physics_frame
	for i in 13:
		var gap:=18.+float(i+1)*5.
		for j in 2:
			var drag:=InputEventScreenDrag.new()
			drag.index=6+j
			drag.position=c+Vector2(gap*(-1. if j==0 else 1.),0)
			root.push_input(drag,true)
		await physics_frame
	touch(6,c-Vector2(83,0),false)
	touch(7,c+Vector2(83,0),false)
	for i in 7: await physics_frame
	verify("ordinary two-pointer pinch magnifies the same camera",field.get_zoom_ratio()>1.2 and camera==root.get_camera_3d())
	await retain_view("Gameplay-pinch.jpg")

func run() -> void:
	assert(OS.get_environment("XDG_DATA_HOME").begins_with("/run/lock/havenline-beta-t08/"))
	if movie:
		root.size=Vector2i(640,400)
	field=Scene.instantiate()
	root.add_child(field)
	current_scene=field
	camera=field.camera
	origin=Vector2(root.size)*Vector2(.19,.78)
	for i in 5: await physics_frame
	field.encounters.remaining=180.
	for wolf in field.enemies.duplicate(): field.encounters._remove(wolf)
	if movie:
		verify("video socket connected",socket.connect_to_host("127.0.0.1",int(OS.get_environment("T08_PORT")))==OK)
		while socket.get_status()==StreamPeerTCP.STATUS_CONNECTING:
			await process_frame
			socket.poll()
	await play_case("wood",Vector2(35,21))
	await play_case("stone",Vector2(43,21))
	verify("normal play uses the same camera and persisted the harvest",root.get_camera_3d()==camera and not field.persist_blocked)
	if movie:
		socket.disconnect_from_host()
		await zoom_witness()
	print("TRANSFER_CLOSURE ",JSON.stringify({"checks":checks,"routes":report,"total_simulation_frames":frame}))
	await Session.drain_field_audio(self,field)
	field.queue_free()
	for i in 4: await process_frame
	quit(int(checks.values().has(false)))
