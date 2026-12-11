extends SceneTree
## Check gathering text against real swept contact on the native bank and pine meshes.
const Session = preload("res://tests/lifecycle_test_profile.gd")
const Opening = preload("res://field_opening.tscn")
var field
var checks := {}
var observed := {}

func _initialize() -> void:
	if not Session.isolated(self, "res://tests/qa_gather_reach.gd"):
		call_deferred("run")

func check(key:String, value:bool) -> void:
	checks[key]=value
	if not value:push_error(key)

func put(feet:Vector3) -> void:
	field.actor.global_position=feet
	field.actor.velocity=Vector3.ZERO
	field.camera.global_position=feet+field.camera_follow_offset
	field.camera.force_update_transform()

func labels() -> Array:
	return [field.context.feedback(field),field.opening_hud.objective_activity.accessibility_name]

func source_test(id:String, material:String, direction:Vector2, ground:Vector2) -> void:
	var source:Node3D=field.add_resource_source(id,material,ground)
	var direction3:=Vector3(direction.x,0.,direction.y).normalized()
	var center:=source.global_position
	var period:float=field.character_kit.duration
	var ticks:=ceili(period*Engine.physics_ticks_per_second)
	var approach:="Chop wood" if material=="wood" else "Mine "+String(field.inventory.TITLES[material]).to_lower()
	var working:="Chopping wood" if material=="wood" else "Mining "+String(field.inventory.TITLES[material]).to_lower()
	var closer:="Move closer to "+approach.to_lower()
	# Start just inside the real broad-phase from each measured bearing.
	var far:=6.
	while far>1.:
		put(center+direction3*far)
		if field.reachable(source):break
		far-=.05
	field.context.reset()
	var started:=-1
	var warned:=-1
	var before:=field.contacts.size() as int
	for frame in ticks*3:
		await physics_frame
		var shown:=labels()
		if field.context.descriptor.get("id","")!=id:continue
		if shown==[approach,approach] and started<0:started=frame
		if shown==[closer,closer] and warned<0:warned=frame
	var names:Array=field.contacts.slice(before).map(func(h):return h.target)
	var miss_contacts:int=names.count(String(source.name))
	var far_labels:=labels()
	var saturated:bool=is_equal_approx(field.context.stationary_turns,1.)
	check(id+" selected edge has neutral then range guidance after a complete orbit",started>=0 and warned-started>=ticks-1 and warned-started<=ticks+12)
	check(id+" repeated stationary misses have stable visible and accessible guidance",miss_contacts==0 and far_labels==[closer,closer] and saturated)
	# Move toward the same source. All strikes still pass the production triangle sweep.
	var hit_frames:Array=[]
	var close_dist:float=2.06 if material=="wood" else maxf(1.,far-.74)
	put(center+direction3*close_dist)
	var previous:float=source.get_meta(field.context.LAST_GATHER_HIT,-INF)
	var flickers:Array=[]
	var genuine:int=0
	for frame in ticks*3:
		await physics_frame
		var now:float=source.get_meta(field.context.LAST_GATHER_HIT,-INF)
		if now>previous:
			previous=now
			genuine+=1
			if genuine<=2:hit_frames.append([frame,labels(),field.context.descriptor.get("id","")])
			if genuine==2:break
		if genuine==1 and labels()!=[working,working]:flickers.append([frame,labels()])
	check(id+" two real strikes immediately publish the correct working label",genuine==2 and hit_frames.all(func(h):return h[1]==[working,working] and h[2]==id))
	check(id+" one-turn contact tolerance avoids label flicker between consecutive strikes",genuine==2 and flickers.is_empty())
	# An earned working label expires after the weapon misses the source again.
	var early_working:=false
	for frame in ticks*2:
		put(center+direction3*minf(far,close_dist+.075*(frame+1)))
		await physics_frame
		if frame==1:early_working=labels()==[working,working]
	check(id+" recent contact is retained briefly then yields to the proved miss",early_working and labels()==[closer,closer])
	observed[id]={"direction":str(direction3),"source_name":str(source.name),"old_contact_targets":names,"edge_radius":far,"working_radius":close_dist,"period":period,"first_neutral":started,"first_hint":warned,"old_contacts":miss_contacts,"hits":hit_frames,"flicker":flickers,"end":labels(),"edge_position":str(field.actor.global_position),"selected":field.context.descriptor}
	put(center+direction3*8.)
	for frame in 3:await physics_frame
	check(id+" leaving the source clears accumulated waiting time",field.context.gather_source!=source.get_instance_id() and field.context.stationary_turns<=3./ticks)

func mixed_focus() -> void:
	var a=field.add_resource_source("adjacent-stone","stone",Vector2(34.03,33.6))
	var b=field.add_resource_source("adjacent-coal","coal",Vector2(32.05,33.6))
	var dir:=Vector3(.94,0,.33).normalized()
	put(a.global_position+dir*2.6)
	field.context.reset()
	for frame in 120:
		await physics_frame
		if a.has_meta(field.context.LAST_GATHER_HIT):break
	check("two adjacent banks attribute only the real initial strike",a.has_meta(field.context.LAST_GATHER_HIT) and not b.has_meta(field.context.LAST_GATHER_HIT) and field.context.descriptor.id=="adjacent-stone" and labels()==["Mining stone","Mining stone"])
	var receipt:float=a.get_meta(field.context.LAST_GATHER_HIT,-INF)
	var swapped:bool=field.set_player_character(2)
	var inherited:=false
	for frame in 4:
		await physics_frame
		inherited=inherited or (a.get_meta(field.context.LAST_GATHER_HIT,-INF)==receipt and labels().has("Mining stone"))
		if field.context.descriptor.get("id","")=="adjacent-stone":break
	var normal_sources:Array=[]
	if swapped and is_instance_valid(field.player_wardrobe.visual):
		for mesh in field.player_wardrobe.visual.find_children("*","MeshInstance3D",true,false):
			for surface in mesh.mesh.get_surface_count():
				var material=mesh.get_active_material(surface)
				if material is BaseMaterial3D and material.normal_texture:
					normal_sources.append(material.normal_texture.resource_path)
	var real_skin:bool=swapped and field.player_wardrobe.visual.is_visible_in_tree() and field.player_wardrobe.target.get_bone_count()>40 and normal_sources.has("res://assets/characters/Character2Compact_2.png")
	check("chosen second lead's live skinned material resolves its own normal map",real_skin)
	observed["roster"]={"normal_maps":normal_sources,"live_skin":real_skin,"swapped":swapped,"lead":field.player_character(),"old_receipt":receipt,"now":field.simulation_time,"physical_receipt":a.get_meta(field.context.LAST_GATHER_HIT,-INF),"labels":labels(),"selected":field.context.descriptor}
	check("swapping the selected lead clears the previous lead's recent hit",swapped and field.player_character()==2 and not inherited and a.get_meta(field.context.LAST_GATHER_HIT,-INF)==receipt and labels()==["Mine stone","Mine stone"])
	# Use the unstruck part of the broad-phase rim. The marker clock
	# changes the incidental axe phase at lead swap, so a nearer bearing
	# can legitimately be struck during the four-tick acquisition.
	put(b.global_position-dir*3.80)
	for frame in 4:await physics_frame
	check("the unstruck neighbor supplies its own true material and neutral cue",field.context.descriptor.id=="adjacent-coal" and not b.has_meta(field.context.LAST_GATHER_HIT) and labels()==["Mine coal","Mine coal"])
	put(a.global_position+dir*3.55)
	for frame in 3:await physics_frame
	check("teleporting back to a recently struck bank starts a new approach",field.context.descriptor.id=="adjacent-stone" and a.get_meta(field.context.LAST_GATHER_HIT,-INF)==receipt and field.simulation_time-receipt<field.character_kit.duration and labels()==["Mine stone","Mine stone"])
	var wolf_at:Vector3=field.actor.global_position+Vector3(.55,0,.15)
	var wolf=field.encounters._add(wolf_at,false,982,wolf_at)
	var held:=true
	for frame in 8:
		await physics_frame
		if frame>1:held=held and field.context.descriptor.kind=="enemy" and labels()==["Defending","Defending"] and field.context.stationary_turns==0.
	check("enemy priority suppresses gathering throughout a defended encounter",held)
	if is_instance_valid(wolf):field.encounters._remove(wolf)
	for frame in 4:await physics_frame
	check("leaving defense reacquires the real material without a stale turn",field.context.descriptor.id=="adjacent-stone" and labels()==["Mine stone","Mine stone"] and field.context.stationary_turns<.1)
	field.unload_resource_source("adjacent-stone")
	field.unload_resource_source("adjacent-coal")
	await physics_frame

func run() -> void:
	field=Opening.instantiate()
	root.add_child(field)
	for frame in 6:await physics_frame
	for wolf in field.enemies.duplicate():field.encounters._remove(wolf)
	field.encounters.remaining=600.
	await source_test("edge-pine","wood",Vector2(.94,.33),Vector2(34.03,33.6))
	check("the objective still names the current step after gathering feedback",
		field.opening_hud.objective.accessibility_name == "Gather firewood")
	field.unload_resource_source("edge-pine")
	await physics_frame
	await source_test("edge-stone-east","stone",Vector2(.94,.33),Vector2(34.03,33.6))
	await source_test("edge-ore-west","metal",Vector2(-.96,.28),Vector2(72.03,68.6))
	field.unload_resource_source("edge-stone-east")
	field.unload_resource_source("edge-ore-west")
	await physics_frame
	await mixed_focus()
	# Use the same production upgrade setter as the purchased extra-orbit offer.
	field.character_kit.set_upgraded(true)
	put(Vector3(118.,0,98.))
	for frame in 30:await physics_frame
	check("purchased-count rig uses the fast ten-tool period",field.character_kit.count==10 and is_equal_approx(field.character_kit.duration,.60))
	await source_test("fast-ore","metal",Vector2(-.96,.28),Vector2(122.32,96.74))
	print("GATHER_REACH ",JSON.stringify({"checks":checks,"measurements":observed}))
	await Session.drain_field_audio(self,field)
	field.queue_free()
	await process_frame
	quit(0 if not false in checks.values() else 1)
