extends "res://tests/field_route.gd"

const Opening = preload("res://field_opening.tscn")
const Crew = preload("res://field_crew.gd")
var crowd_setup := {}
var cue_log: Array = []
var states: Array = []
var scene_ready: Dictionary
var case_name := OS.get_environment("SYNC_CASE")
var clip_dir := OS.get_environment("SYNC_DIR")

func stamp()->Dictionary:
	return {"physics": Engine.get_physics_frames(), "process": Engine.get_process_frames(), "drawn": Engine.get_frames_drawn()}

func cue(key: String, clock: float, voice: int)->void:
	var row := stamp()
	row.merge({"cue":key, "game_audio_clock":clock, "allocated_voice":voice})
	cue_log.append(row)

func sample()->void:
	var current := stamp()
	var music := {}
	for key in field.sound._loops:
		var player: AudioStreamPlayer = field.sound._loops[key]
		if player.bus == field.sound.MUSIC:
			music[key] = [player.playing, player.volume_db, player.stream_paused]
	current.merge({"actor":pt(field.actor.global_position), "hp":field.player_hp,
		"carry":field.inventory.carried.duplicate(true), "objective":field.opening_hud.objective.accessibility_name,
		"output_muted":AudioServer.is_bus_mute(AudioServer.get_bus_index(field.sound.OUTPUT)),
		"music_muted":AudioServer.is_bus_mute(AudioServer.get_bus_index(field.sound.MUSIC)),
		"music":music,"normal_camera":root.get_camera_3d()==camera})
	if case_name=="crowd":
		var workers=field.survivor
		var worksite=workers.active_worksite()
		var worksite_id:=str(worksite.get_meta("field_source_id",worksite.name)) if is_instance_valid(worksite) else ""
		var threats: Array=[]
		for enemy in field.enemies:
			if is_instance_valid(enemy):
				threats.append({"id":String(enemy.name),"hp":enemy.hp,"state":enemy.state,"position":pt(enemy.global_position),"onscreen":camera.is_position_in_frustum(enemy.global_position+Vector3.UP*.55)})
		current.merge({"wolves":threats,"worker_source":worksite_id,"worker_mode":workers.actor.mode,"worker_phase":workers.phase,"worker_contacts":workers.contacts,"worker_position":pt(workers.actor.global_position),"worker_onscreen":workers.actor.is_visible_in_tree() and camera.is_position_in_frustum(workers.actor.global_position+Vector3.UP*.75),"owl_state":field.owl.state,"owl_onscreen":field.owl.is_visible_in_tree() and camera.is_position_in_frustum(field.owl.global_position),"owl_position":pt(field.owl.global_position),"worker_deliveries":field.inventory.settlement.worker_deliveries,"owl_hits":field.inventory.settlement.owl_hits})
	states.append(current)

func fund_crew_plot(at: Vector3, kind: String, count: int)->void:
	field.actor.global_position=at
	for i in count:
		assert(field.inventory.collect("av-fixture-%s-%d" % [kind,i],kind))
	field.carry.sync()
	for i in 150:
		field.settlement_loop.works.advance(1./60.)
		field.carry.advance(1./60.)

func setup_crowd()->void:
	var book=field.inventory
	for id in ["center_hearth","expansion_1","storage_wood"]:
		for kind in book.remaining(id):
			for i in int(book.remaining(id)[kind]):
				assert(book.collect("av-camp-%s-%s-%d" % [id,kind,i],kind) and book.payment(id,kind,false))
	field._apply_hearth(true,false)
	field.reveal_countdown=-1.
	fund_crew_plot(field.settlement_loop.works.PLOT_AT,"wood",book.survivor_cost)
	field.actor.global_position=field.survivor.RESCUE
	field.survivor.advance(1./60.)
	fund_crew_plot(Crew.ROOST_AT,"meat",Crew.OWL_MEAT)
	assert(book.settlement.survivor_paid and book.settlement.rescued and Crew.owns_owl(book.settlement))
	crowd_setup={"starting_journal":book.settlement.duplicate(true),"note":"Staged camp and test-funded real paid crew/roost via production ledger and receipt paths; external quarry, two registered wolves. Normal AI, damage, gathering, cargo from here."}

func encounter()->void:
	var stone=field.resource_rock
	if case_name=="crowd":
		setup_crowd()
		stone=field.add_resource_source("crowd-quarry","stone",Vector2(-3.9,10.85))
	var center:Vector3=stone.global_position
	var home:=center+Vector3(1.8,0,-1.8)
	field.actor.global_position=home
	camera.global_position=home+field.camera_follow_offset
	field.character_kit.rest()
	var at:=home+Vector3(4,0,2)
	field.encounters._add(at,false,854,at)
	if case_name=="crowd":
		var other:=home+Vector3(-2.,0,2.25)
		field.encounters._add(other,false,855,other)
	var target:=center+Vector3(.85,0,-.85)
	scene_ready=stamp()
	for i in (335 if case_name=="crowd" else 330):
		if i<145:
			move_to([target.x,target.z],.13)
		elif i<260 and not field.drops.is_empty():
			for drop in field.drops.values():
				move_to([drop.at.x,drop.at.z],.13)
				break
		else:
			steer(Vector2.ZERO)
		if i%4==0:sample()
		await physics_frame

func salvage()->void:
	var donor=field.fuel_salvage
	var far:Vector3=donor.SITE+Vector3.RIGHT*2.7
	var near:Vector3=donor.SITE+Vector3.RIGHT*1.45
	field.actor.global_position=far
	camera.global_position=far+field.camera_follow_offset
	field.actor.rotation.y=-PI*.5
	field.character_kit.rest()
	scene_ready=stamp()
	var parked:=false
	for i in 175:
		if field.inventory.carried.fuel>0:
			move_to([far.x,far.z],.18)
		elif donor.supply<donor.MAX_STOCK:
			for drop in field.drops.values():
				if drop.kind=="fuel":
					move_to([drop.at.x,drop.at.z],.12)
					break
		elif not parked:
			parked=move_to([near.x,near.z],.22)
		else:
			steer(Vector2.ZERO)
		if i%4==0:sample()
		await physics_frame

func run()->void:
	field=Opening.instantiate()
	root.add_child(field)
	current_scene=field
	camera=field.camera
	field.sound.cue_started.connect(cue)
	origin=root.get_visible_rect().size*Vector2(.17,.68)
	for i in 10:await physics_frame
	for enemy in field.enemies.duplicate():field.encounters._remove(enemy)
	field.encounters.remaining=360.
	var first:int=field.events.size()
	if case_name in ["quarry","crowd"]: await encounter()
	else: await salvage()
	steer(Vector2.ZERO)
	sample()
	var result={"case":case_name,"scene":field.scene_file_path,"start":scene_ready,"end":stamp(),
		"physics_rate":Engine.physics_ticks_per_second,"movie_rate":30,"audio_driver":AudioServer.get_driver_name(),"mix_rate":AudioServer.get_mix_rate(),
		"events":field.events.slice(first),"voices":cue_log,"states":states,"fuel_remaining":field.fuel_salvage.supply,"setup":crowd_setup}
	var receipt=FileAccess.open(clip_dir.path_join("Gameplay.json"),FileAccess.WRITE)
	receipt.store_string(JSON.stringify(result,"  "));receipt.close()
	await preload("res://tests/lifecycle_test_profile.gd").drain_field_audio(self,field)
	field.queue_free()
	await process_frame
	await process_frame
	quit()
