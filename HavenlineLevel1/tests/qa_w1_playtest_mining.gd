extends SceneTree
const Session = preload("res://tests/lifecycle_test_profile.gd")
const DT := 1.0 / 60.0
var field
var failures: Array[String] = []

func _initialize() -> void:
	if not Session.isolated(self,"res://tests/qa_w1_playtest_mining.gd"): run.call_deferred()

func run() -> void:
	field = load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	await physics_frame
	field.encounters.remaining = 600
	var streamed = field.add_resource_source("test-bank","stone", Vector2(34,33))
	field.field_env.set_perimeter(1,false)
	field._site_starter_quarry()
	var adjacent = field.add_resource_source("test-adjacent-pine","wood",Vector2(37,33))
	for offset: Vector3 in [Vector3.FORWARD,Vector3.LEFT,Vector3.RIGHT,Vector3.BACK]:
		field.actor.global_position = field.resource_rock.global_position + offset*2.0
		print("fence offset=",offset," permitted=",field.orbit_permitted_at(field.actor.global_position),
			" clear=",field.field_env.travel_clear(field.actor.global_position,field.resource_rock.position))
	if adjacent == null: failures.append("missing adjacent pine")
	for bank in [field.resource_rock,streamed]:
		for axes in [1,3]:
			field.character_kit.set_count(axes)
			for distance: float in [0.6,1.5,2.5,3.3]:
				var id: String = bank.get_meta("field_source_id")
				field.lifecycle.advance(5.0)
				field.lifecycle.partial.erase(id)
				bank.restore_strikes(0)
				field.character_kit.rest()
				field.actor.global_position = bank.global_position + Vector3.BACK * distance
				var permitted: bool = field.orbit_permitted_at(field.actor.global_position)
				var start: int = field.contacts.size()
				var event_start: int = field.events.size()
				var before: int = field.inventory.carried.stone
				for tick in 180:
					field.step_tree(DT)
					field._step_character(DT,0.0)
					if field.lifecycle.cooling.has(id): break
				var hits: int = field.contacts.slice(start).filter(func(c):return c.target==bank.name).size()
				print("bank=",id," axes=",axes," distance=",distance," permitted=",permitted," strikes=",hits)
				if hits != 3 or not field.lifecycle.cooling.has(id):
					failures.append("%s %d axes did not break at %.2f m" % [id,axes,distance])
				if field.lifecycle.cooling.has(id):
					var impacts: int = field.events.slice(event_start).filter(func(e):return e.event == "impact_stone" and e.get("source_id","")==id).size()
					if impacts != 3: failures.append("stone cue count %d on %s" % [impacts,id])
					for tick in 65:
						field.simulation_time += DT
						field._step_drops(DT)
						field.carry.advance(DT)
					if field.inventory.carried.stone-before != 6: failures.append("missing credited stone for %s at %.2f" % [id,distance])
					field.lifecycle.advance(4.99)
					if bank.phase == "seated": failures.append("early regrow")
					field.lifecycle.advance(0.01)
					if bank.phase != "seated": failures.append("missing regrow")
	# A selected bank with no accepted strike must never report "Mining stone".
	field.context.descriptor = {"kind":"gather","id":"test-bank","state":"blocked_range"}
	field.simulation_time += 2.0
	if field.context.feedback(field) != "Move closer to mine stone":
		failures.append("no range guidance for the selected bank")
	for reason in failures: printerr(reason)
	await Session.drain_field_audio(self,field)
	field.queue_free()
	await process_frame
	await process_frame
	quit(int(not failures.is_empty()))
