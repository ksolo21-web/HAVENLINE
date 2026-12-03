extends "res://tests/field_route.gd"

const Scene = preload("res://field_opening.tscn")
const Session = preload("res://tests/lifecycle_test_profile.gd")
const VALUES := {"wood":3,"stone":6,"slate":7,"metal":8,"coal":9}
const DT := 1.0/60.0
var results := {}
var data := {}

func check(note: String, passed: bool) -> void:
	results[note] = passed
	if not passed: push_error(note)

func cycle(kind: String, number: int) -> void:
	var source_id := "t09-"+kind
	var center := Vector2(35.+number*8.,21.)
	var node: Node3D = field.add_resource_source(source_id,kind,center)
	var actor_origin := Vector3(center.x+1.25,0.,center.y)
	field.actor.global_position=actor_origin
	field.character_kit.rest()
	var owned_before: int=field.inventory.carried[kind]
	var contacts := []
	var event_start: int=field.events.size()
	var begin_drop: int=field.drop_id
	var before := 0
	var last := -1
	for i in 320:
		field.simulation_time+=DT
		field._step_character(DT,0.)
		field.step_tree(DT)
		if node.strikes>before:
			before=node.strikes
			var hit: Vector3=field.character_kit.hit_position
			var ev: Dictionary=field.events.slice(event_start).filter(func(row): return row.event=="impact_"+kind).back()
			var distance := Vector2(hit.x-node.global_position.x,hit.z-node.global_position.z).length()
			contacts.append({"tick":i,"turn":field.character_kit.turn_id,"point":[hit.x,hit.y,hit.z],"distance_from_pivot":distance,
				"surface_audio_cue":hit.is_finite() and absf(ev.x-hit.x)<=.006 and absf(ev.z-hit.z)<=.006})
		if not field.is_source_available(source_id):
			last=i
			break
	var amount: int=VALUES[kind]
	var drops: Array[String] = []
	for token: String in field.drops:
		if token in drops or field.drops[token].kind != kind or token.get_slice("-",1).to_int()<=begin_drop:continue
		drops.append(token)
	check(kind+" requires three physical orbit contacts with the approved axe",contacts.size()==3 and field.character_kit.equipped=="axe")
	check(kind+" accepted impacts have matching surface cues",contacts.all(func(row):return row.surface_audio_cue and row.distance_from_pivot>.025))
	check(kind+" completes with its exact yield and becomes unharvestable",last>0 and drops.size()==amount and not field.reachable(node))
	check(kind+" depleted receipt cannot pay twice",not field.lifecycle.finish_harvest(node) and field.drops.size()==drops.size())
	for token: String in drops:
		if not field.drops.has(token): continue
		field.actor.global_position=field.drops[token].at
		field._step_drops(.31)
	for frame in 64: field.carry.advance(DT)
	check(kind+" all distinct tokens use the real carried pickup",field.inventory.carried[kind]==owned_before+amount and drops.all(func(token):return field.inventory.collected.get(token)==kind))
	field.lifecycle.advance(4.99)
	check(kind+" returns only after five played seconds",not field.is_source_available(source_id))
	field.lifecycle.advance(.01)
	check(kind+" same identity restores the live undamaged mesh",field.is_source_available(source_id) and node.strikes==0 and node.phase==("rooted" if kind=="wood" else "seated"))
	var restored=field.Inventory.new()
	check(kind+" preserves exact source and actor balances on cold read",restored.configure(field.inventory.configured_costs) and field.field_save.load_into(restored)==OK and restored.carried[kind]==owned_before+amount)
	data[kind]={"contacts":contacts,"yield":drops.size(),"depleted_tick":last,"tool":field.character_kit.equipped}
	field.unload_resource_source(source_id)

func run() -> void:
	assert(OS.get_environment("XDG_DATA_HOME").begins_with("/run/lock/havenline-beta-t08/"))
	field=Scene.instantiate()
	root.add_child(field)
	current_scene=field
	for i in 3: await physics_frame
	field.set_physics_process(false)
	field.encounters.remaining=180.
	for wolf in field.enemies.duplicate(): field.encounters._remove(wolf)
	var number := 0
	for kind: String in VALUES:
		await cycle(kind,number)
		number+=1
	check("whole field keeps a writable coherent lease",not field.persist_blocked)
	print("TRANSFER_CLOSURE ",JSON.stringify({"checks":results,"sources":data}))
	await Session.drain_field_audio(self,field)
	field.queue_free()
	for i in 4: await process_frame
	quit(int(results.values().has(false)))
