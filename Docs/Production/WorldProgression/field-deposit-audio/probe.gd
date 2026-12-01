extends "res://tests/qa_t11_basic_placement.gd"

var cues: Array[Dictionary] = []
var contacts: Array[Dictionary] = []

func record_cue(cue: String, _audio_clock: float, _voice: int) -> void:
	if cue.begins_with("deposit_") or cue.begins_with("step_"):
		cues.append({"cue":cue,"time":snappedf(field.simulation_time, .001)})

func record_contact(kind: String, destination: String, units: int, sequence: int) -> void:
	if destination == field.carry.STOCK:
		contacts.append({"cue":"deposit_"+kind,"time":snappedf(field.simulation_time,.001),"units":units,"sequence":sequence})

func writer(_profile: String) -> void:
	var args := OS.get_cmdline_user_args()
	var units := 64 if "--grouped" in args else 32
	var muted := "--muted-cues" in args
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone"]:
		open_site(id)
	field.actor.position = field.depot.APRON + Vector3(0,0,2.07)
	supply("wood",units)
	supply("stone",units)
	field.carry.sync(true)
	field._persist_world()
	field.events.clear()
	field.sound.set_muted(muted,false)
	field.sound.cue_started.connect(record_cue)
	field.carry.raw_landed.connect(record_contact)
	var tile: Vector3 = field.depot.SITE + Vector3(.03,0,.43)
	for tick in 600:
		move_to([tile.x,tile.z],.18)
		if field.inventory.stored.wood == units and field.inventory.stored.stone == units and not contacts.is_empty():
			break
		await physics_frame
	steer(Vector2.ZERO)
	for tick in 30: await physics_frame
	var steps := cues.filter(func(c): return c.cue.begins_with("step_"))
	var step_events: Array = field.events.filter(func(c): return c.event.begins_with("step_"))
	var deposits := cues.filter(func(c): return c.cue.begins_with("deposit_"))
	var deposit_events: Array = field.events.filter(func(c): return c.event in ["deposit_wood","deposit_stone"])
	var total: int=contacts.reduce(func(sum,c):return sum+c.units,0)
	verify("native mixed credit and landing events agree at full load", total==2*units and field.inventory.stored.wood==units and field.inventory.stored.stone==units and deposit_events.size()==contacts.size())
	verify("real joystick creates footsteps independently of mute",not step_events.is_empty())
	verify("muting suppresses cues without affecting game event generation",not muted or cues.is_empty())
	if not muted:
		verify("each deposit cue corresponds to a same-tick arrival of its own material",not deposits.is_empty() and deposits.all(func(c):return contacts.any(func(a):return a.cue==c.cue and a.time==c.time)))
		verify("both materials start at least one cue",deposits.any(func(c):return c.cue=="deposit_wood") and deposits.any(func(c):return c.cue=="deposit_stone"))
		verify("each footstep cue lines up with a same-tick movement event",not steps.is_empty() and steps.all(func(c):return step_events.any(func(a):return a.event==c.cue and a.t==c.time)))
		verify("no deposit sound is deferred after the final arrival",deposits.back().time<=contacts.back().time)
	var per_material := {}
	for kind in ["deposit_wood","deposit_stone"]:
		var hits := deposits.filter(func(c):return c.cue==kind)
		var arrivals := contacts.filter(func(c):return c.cue==kind)
		per_material[kind]={"cue_starts":hits.size(),"landings":arrivals.size(),"cue_times":hits.map(func(c):return c.time),"last_landing":arrivals.back().time if not arrivals.is_empty() else null}
	report={"muted":muted,"units":total,"footstep_events":step_events.size(),"footstep_cues":steps.size(),"deposit":per_material}
