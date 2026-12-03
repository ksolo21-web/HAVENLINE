extends "res://tests/field_route.gd"

const Opening = preload("res://field_opening.tscn")
const Session = preload("res://tests/lifecycle_test_profile.gd")
const VIEW := Vector2i(240, 208)
const ANGLES := [0., -90., -145., 180., 90., 45.]
const DIAGNOSTIC_LAYER := 1 << 19
var diagnostic := Camera3D.new()
var socket := StreamPeerTCP.new()
var port := OS.get_environment("HLC_PRY_FILM_PORT").to_int()
var sample_index := 0
var data_names_role := 0
var hz := 60
var print_traces := false
var frame := 0
var role := 0
var trace: FileAccess
var results := {}
var ordinary_shot := false
var detail_viewport: SubViewport
var detail_camera: Camera3D
var detail_done := {}
var detail_counts := {}
var masked_hud := []
var floor_mesh := MeshInstance3D.new()
var key_light := DirectionalLight3D.new()
var measure := {}

func isolate(parent: Node3D) -> void:
	for part in parent.find_children("*", "GeometryInstance3D", true, false):
		if part is MeshInstance3D or part is MultiMeshInstance3D:
			part.layers |= DIAGNOSTIC_LAYER

func initialize_diagnostic() -> void:
	var light := Environment.new()
	light.background_mode = Environment.BG_COLOR
	light.background_color = Color("#94a9b8")
	light.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	light.ambient_light_color = Color("#f2f5ff")
	light.ambient_light_energy = .80
	diagnostic.environment = light
	root.add_child(key_light)
	key_light.rotation_degrees = Vector3(-65., -30., 0.)
	key_light.light_cull_mask = DIAGNOSTIC_LAYER
	key_light.light_energy = .85
	key_light.shadow_enabled = true
	var snow := PlaneMesh.new()
	snow.size = Vector2(100., 100.)
	var base := StandardMaterial3D.new()
	var pattern:=Image.create_empty(128,128,false,Image.FORMAT_RGB8)
	pattern.fill(Color("#b9cfda"))
	pattern.fill_rect(Rect2i(0,0,2,128),Color("#889ca7"))
	pattern.fill_rect(Rect2i(0,0,128,2),Color("#889ca7"))
	pattern.generate_mipmaps()
	base.albedo_texture=ImageTexture.create_from_image(pattern)
	base.uv1_scale=Vector3(250.,250.,1.)
	base.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	base.roughness = 1.0
	snow.material = base
	floor_mesh.mesh = snow
	floor_mesh.layers = DIAGNOSTIC_LAYER
	root.add_child(floor_mesh)
	floor_mesh.global_position = Vector3(13.3, -.018, -12.3)
	isolate(field.hero_model)
	isolate(field.fuel_salvage)
	isolate(field.carry.rack)
	for slot in field.character_kit.slots:
		isolate(slot.axe)

func review_closeup(label: String, local_offset:Vector3, yaw:float, elevation:float, span:float) -> void:
	var body:Node3D=field.actor
	var aim:Vector3=body.to_global(local_offset)
	var horizontal:Vector3=body.global_basis.z*cos(deg_to_rad(yaw))+body.global_basis.x*sin(deg_to_rad(yaw))
	detail_camera.global_position=aim+horizontal*2.65+Vector3.UP*elevation
	detail_camera.look_at(aim)
	detail_camera.size=span
	detail_camera.force_update_transform()
	detail_viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
	RenderingServer.force_draw(false,1./60.)
	var im:=detail_viewport.get_texture().get_image()
	assert(im.save_jpg(OS.get_environment("HLC_PRY_OUTPUT").path_join(label+".jpg"),.91)==OK)

func review_details(phase: String) -> void:
	if not detail_viewport:return
	detail_counts[phase]=int(detail_counts.get(phase,0))+1
	var fuel=field.fuel_salvage
	if phase=="work" and fuel.working and fuel.tool.visible and fuel.elapsed/fuel.CYCLE>.57 and not detail_done.has("work"):
		detail_done["work"]=true
		review_closeup("Working-hand-and-tool",Vector3(-.10,.92,.25),53.,.31,1.22)
		review_closeup("Working-cuffs-and-stance",Vector3(0,.38,.02),-65.,.34,.92)
	if phase=="leave_before_contact" and int(detail_counts[phase])==3:
		review_closeup("Pivot-boot-contact",Vector3(0,.36,0),60.,.36,.87)
	if phase=="loaded_cruise_run" and int(detail_counts[phase])==8:
		review_closeup("Running-pack-and-belt",Vector3(0,.89,-.16),-145.,.43,1.27)
		review_closeup("Running-boot-and-hem",Vector3(0,.31,0),-87.,.30,.94)

func record_fit() -> void:
	var donor = field.fuel_salvage
	if not donor.working or not donor.tool.visible: return
	var motion = field.character_motion if role == 1 else donor.alternative_motion
	var fit: Dictionary = donor.PRY_FITS[role]
	var right: int = motion.arms[1][2]
	var frame: Transform3D = motion.rig.get_bone_global_pose(right)
	var palm: Vector3 = motion.rig.to_global(frame * (fit.palm as Vector3))
	var handle: Vector3 = donor.tool.to_global(fit.grip)
	measure["palm_samples"] += 1
	measure["max_palm_error_m"] = maxf(measure.max_palm_error_m,palm.distance_to(handle))
	var tip: Vector3 = donor.tool.to_global(donor.TIP)
	if donor.feedback_left > 0. and absf(donor.elapsed/donor.CYCLE-donor.CONTACT_PHASE)<.045:
		measure["contact_samples"] += 1
		measure["max_contact_error_m"] = maxf(measure.max_contact_error_m,tip.distance_to(donor.impact.global_position))


func record_motion(detail:String) -> void:
	var rig:Skeleton3D=field.player_wardrobe.source if role==1 else field.player_wardrobe.target
	var pts:PackedVector3Array = field.gait_motor._contacts() if role==1 else field.player_wardrobe.tread.points()
	if data_names_role!=role:
		data_names_role=role
		var names:=[]; var lr:=[]
		for b in rig.get_bone_count(): names.append(rig.get_bone_name(b))
		if role==1:
			for s in field.gait_motor.samples: lr.append(int(s[0].x<0))
		else:
			for s in field.player_wardrobe.tread.soles: lr.append(s[0])
		print("C5_NAMES ",JSON.stringify([role,names,lr]))
	var values:=PackedFloat32Array()
	for i in rig.get_bone_count()+3:
		var frame_:Transform3D
		if i<rig.get_bone_count(): frame_=rig.global_transform*rig.get_bone_global_pose(i)
		elif i==rig.get_bone_count():frame_=field.actor.global_transform
		elif i==rig.get_bone_count()+1:frame_=field.carry.rack.global_transform
		else:frame_=field.fuel_salvage.tool.global_transform
		var rot:=frame_.basis.orthonormalized().get_rotation_quaternion()
		var sc:=frame_.basis.get_scale()
		values.append_array([frame_.origin.x,frame_.origin.y,frame_.origin.z,rot.x,rot.y,rot.z,rot.w,sc.x,sc.y,sc.z])
	for p in pts: values.append_array([p.x,p.y,p.z])
	var d=field.fuel_salvage
	print("C5_POSE ",JSON.stringify([role,sample_index,detail,d.working,d.elapsed,d.supply,d.tool.visible,field.character_kit.active,field.inventory.carried.fuel,Marshalls.raw_to_base64(values.to_byte_array())]))

func sample(detail: String, capture := true) -> void:
	await physics_frame
	await process_frame
	record_fit()
	if role==1 and OS.get_environment("HLC_C5_DEBUG")=="1" and (sample_index in range(62,79) or sample_index in range(190,227) or sample_index in range(273,340)):
		var m=field.gait_motor
		print("PIV ",JSON.stringify([sample_index,detail,field.actor.global_rotation.y,field.actor.velocity.length(),m.special,m.support,m.beat,m.beat_time,m.launch_remaining,m.bridge,m.launch_support,field.fuel_salvage.working,m._heights().x,m._heights().y,field.character_kit.locomotion.moving_weight,field.character_kit.locomotion.stride_hz,m.floor_pending]))
	if print_traces: record_motion(detail)
	if capture and port > 0 and sample_index % maxi(1,hz/15) == 0:
		isolate(field.carry.rack)
		if not ordinary_shot and field.inventory.carried.fuel == 1 and field.carry.flights.is_empty():
			ordinary_shot = true
			camera.global_position = field.actor.global_position + field.camera_follow_offset
			camera.current = true
			# Same camera and displayed HUD as play, with the one settled can in the pack.
			for canvas in masked_hud: canvas.show()
			RenderingServer.force_draw(false,1. / 60.)
			var gameplay := root.get_texture().get_image()
			assert(gameplay.save_jpg(OS.get_environment("HLC_PRY_OUTPUT").path_join("First-fuel-gameplay.jpg"),.86)==OK)
			for canvas in masked_hud: canvas.hide()
			diagnostic.current = true
		review_details(detail)
		var actor: Node3D = field.actor
		var aim := actor.global_position + Vector3.UP * .81 + actor.global_basis.z * .18
		var strip := Image.create_empty(VIEW.x * 3, VIEW.y * 2, false, Image.FORMAT_RGB8)
		var index := 0
		for angle in ANGLES:
			var theta := deg_to_rad(angle)
			var offset := (actor.global_basis.z * cos(theta) + actor.global_basis.x * sin(theta)) * 3.3
			diagnostic.global_position = aim + offset + Vector3.UP * .67
			diagnostic.look_at(aim)
			diagnostic.force_update_transform()
			RenderingServer.force_draw(false, 1. / 60.)
			var shot := root.get_texture().get_image()
			assert(shot.get_size() == VIEW)
			shot.convert(Image.FORMAT_RGB8)
			strip.blit_rect(shot, Rect2i(Vector2i.ZERO, VIEW), Vector2i(index % 3 * VIEW.x, floori(index / 3.) * VIEW.y))
			index += 1
		assert(socket.put_data(strip.get_data()) == OK)
		var donor = field.fuel_salvage
		trace.store_line(JSON.stringify({"frame":frame,"role":role,"phase":detail,"sample":sample_index,
			"working":donor.working,"cycle":donor.elapsed,"stock":donor.supply,"visible_pry":donor.tool.visible,
			"orbit":field.character_kit.active,"actor_position":str(actor.global_position)}))
		trace.flush()
		frame += 1
	sample_index += 1

func inspect_role(number: int) -> void:
	role = number
	measure = {"palm_samples":0,"max_palm_error_m":0.,"contact_samples":0,"max_contact_error_m":0.}
	var donor = field.fuel_salvage
	var at: Vector3 = donor.SITE
	var near := at + Vector3.RIGHT * 1.45
	var far := at + Vector3.RIGHT * 2.7
	field.actor.global_position = far
	field.actor.rotation.y = -PI * .5
	assert(field.set_player_character(role) or field.player_character() == role)
	if role != 1 and port > 0: isolate(field.player_wardrobe.visual)
	for i in 9*(hz/60): await sample("settled")
	var initial_stock: int = donor.supply
	for i in 75*(hz/60):
		var reached := move_to([near.x, near.z], .18)
		await sample("approach")
		if reached: break
	steer(Vector2.ZERO)
	var hit := false
	for i in 111*(hz/60):
		await sample("work")
		if donor.supply == initial_stock - 1: hit = true
		if hit and donor.working and donor.elapsed < .025:
			break
	var recovered: bool = hit and donor.elapsed < .025
	for i in 15*(hz/60): await sample("second_anticipation")
	var preempted: bool = donor.working and donor.elapsed > .08 and donor.elapsed < donor.CYCLE * donor.CONTACT_PHASE
	for i in 54*(hz/60):
		var reached := move_to([far.x, far.z], .19)
		await sample("leave_before_contact")
		if reached: break
	steer(Vector2.ZERO)
	for i in 18*(hz/60): await sample("ordinary_orbit")
	# Continue outside the work radius at both ordinary analog movement rates.
	for speed in [.30, .97]:
		steer(Vector2(.68,.32).normalized()*speed)
		for i in int(hz*1.42):
			await sample("loaded_launch_run" if speed<.5 else "loaded_cruise_run")
	steer(Vector2.ZERO)
	for i in int(hz*.68): await sample("loaded_stop")
	var safe: bool = field.character_kit.active and not donor.tool.visible and not donor.working
	results[str(role)] = {"one_contact":donor.supply==initial_stock-1, "complete_cycle":recovered,
		"interrupted_before_contact":preempted, "returned_to_orbit":safe}
	print("PRY_ROLE ", role, " ", JSON.stringify({"checks":results[str(role)],"measurement":measure}))

func inspect_stockroom(number:int)->void:
	role = number
	measure = {"palm_samples":0,"max_palm_error_m":0.,"contact_samples":0,"max_contact_error_m":0.}
	for id in ["center_hearth","expansion_1","storage_wood"]:
		if field.inventory.complete(id): continue
		var bill:Dictionary=field.inventory.remaining(id)
		for kind:String in bill:
			for n in int(bill[kind]):
				assert(field.inventory.collect("c5-aisle-%s-%s-%d"%[id,kind,n],kind))
				field.inventory.payment(id,kind,false)
		field._finish_purchase(id)
		field._apply_hearth(true,false)
		field.reveal_countdown=-1.
	if field.inventory.carried.slate==0:
		for n in 4:
			assert(field.inventory.collect("c5-aisle-load-%d"%n,"slate"))
	field.carry.sync()
	assert(field.set_player_character(role) or field.player_character()==role)
	if port>0 and role!=1:isolate(field.player_wardrobe.visual)
	var at:Vector3=field.depot.SITE
	field.actor.global_position=at+Vector3(.08,0,2.45)
	field.actor.rotation.y=PI
	for n in int(.35*hz): await sample("depot_standing")
	for direction in ["in","out"]:
		var target:Vector3=at+Vector3(.08,0,.40 if direction=="in" else 2.40)
		for n in int(hz*3.05):
			var reached:=move_to([target.x,target.z],.055)
			await sample("depot_walk")
			if reached:break
		steer(Vector2.ZERO)
		for n in int(.55*hz): await sample("depot_stop")
	print("DEPOT ",role," ", field.depot.house.tier," ",field.actor.position," slate ",field.inventory.carried.slate)

func run() -> void:
	hz=maxi(60,OS.get_environment("HLC_C5_HZ").to_int())
	Engine.physics_ticks_per_second=hz
	print_traces=OS.get_environment("HLC_C5_TRACE")=="1"
	if port > 0:
		root.size = VIEW
		socket.connect_to_host("127.0.0.1", port)
		for i in 180:
			socket.poll()
			if socket.get_status()==StreamPeerTCP.STATUS_CONNECTED: break
			OS.delay_msec(10)
			await process_frame
		assert(socket.get_status()==StreamPeerTCP.STATUS_CONNECTED)
		trace = FileAccess.open(OS.get_environment("HLC_PRY_OUTPUT").path_join("Frames.jsonl"), FileAccess.WRITE)
	field = Opening.instantiate()
	root.add_child(field)
	current_scene = field
	camera = field.camera
	origin = Vector2(52., float(root.size.y)-42.)
	for i in 9*(hz/60): await physics_frame
	for enemy in field.enemies.duplicate(): field.encounters._remove(enemy)
	field.encounters.remaining = 600.
	if port > 0:
		diagnostic.projection = Camera3D.PROJECTION_ORTHOGONAL
		diagnostic.size = 2.57
		diagnostic.near = .1
		diagnostic.far = 27.
		diagnostic.cull_mask = DIAGNOSTIC_LAYER
		initialize_diagnostic()
		root.add_child(diagnostic)
		diagnostic.current = true
		if OS.get_environment("HLC_C5_DETAIL")=="1":
			detail_viewport=SubViewport.new()
			detail_viewport.size=Vector2i(600,500)
			detail_viewport.world_3d=field.get_world_3d()
			detail_viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
			root.add_child(detail_viewport)
			detail_camera=Camera3D.new()
			detail_camera.projection=Camera3D.PROJECTION_ORTHOGONAL
			detail_camera.cull_mask=DIAGNOSTIC_LAYER
			detail_camera.environment=diagnostic.environment
			detail_viewport.add_child(detail_camera)
			detail_camera.current=true
		for canvas in field.find_children("*", "CanvasLayer", true, false):
			if canvas.visible:
				masked_hud.append(canvas)
				canvas.hide()
		for text in field.find_children("*", "Label3D", true, false): text.layers = 2
	var selected := OS.get_environment("HLC_PRY_ONLY").to_int()
	for number in range(1,5):
		if selected == 0 or selected == number:
			if OS.get_environment("HLC_C5_DEPOT")=="1":await inspect_stockroom(number)
			else:await inspect_role(number)
	if port > 0:
		trace.close()
		socket.disconnect_from_host()
		diagnostic.queue_free()
		if detail_viewport:detail_viewport.queue_free()
		floor_mesh.queue_free()
		key_light.queue_free()
	else:
		diagnostic.free()
		floor_mesh.free()
		key_light.free()
	print("PRY_PLAYBACK ", JSON.stringify({"frames":frame,"checks":results}))
	await Session.drain_field_audio(self, field)
	field.queue_free()
	await process_frame
	quit(int(results.values().any(func(r): return r.values().has(false))))
