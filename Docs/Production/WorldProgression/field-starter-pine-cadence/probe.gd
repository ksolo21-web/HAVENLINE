extends "res://tests/qa_t11_basic_placement.gd"

var cues: Array[Dictionary] = []

func cue_started(cue: String, _clock: float, _voice: int) -> void:
	if cue in ["impact_wood","deplete_wood","drop_wood","regrow_wood"]:
		cues.append({"id":cue,"t":snappedf(field.simulation_time,.001)})

func events_at(id: String, at: Vector3) -> Array:
	return field.events.filter(func(e):return e.event==id and Vector2(e.x,e.z).distance_to(Vector2(at.x,at.z))<.03)

func writer(_profile: String) -> void:
	var source: Node3D=field.resource_tree
	var at:=source.global_position
	var id:=String(source.get_meta("field_source_id"))
	field.sound.cue_started.connect(cue_started)
	field.actor.global_position=at+Vector3(2.18,0,0)
	field.camera.global_position=field.actor.global_position+field.camera_follow_offset
	field.events.clear()
	var cycles:=0
	var credits:Array[Dictionary]=[]
	var known:Dictionary={}
	var seen_regrowth:=false
	for tick in 1700:
		await physics_frame
		var depletions:=events_at("deplete_wood",at)
		if depletions.size()>cycles:
			cycles+=1
			var tokens:Array[String]=[]
			for token: String in field.drops:
				var drop: Dictionary=field.drops[token]
				if drop.kind=="wood" and drop.at.distance_to(at)<1.75 and not known.has(token):
					tokens.append(token)
					known[token]=true
			credits.append({"t":depletions.back().t,"tokens":tokens,"unavailable":not field.is_source_available(id)})
			field.actor.global_position=at+Vector3(3.65,0,0)
			if cycles>=2:break
		if cycles==1 and not seen_regrowth and not events_at("regrow_wood",at).is_empty():
			seen_regrowth=true
			field.actor.global_position=at+Vector3(2.18,0,0)
	verify("same native starter pine credits two distinct harvests",credits.size()==2 and seen_regrowth and credits.all(func(c):return c.unavailable))
	if checks.values().has(false):return
	var impacts:Array=field.events.filter(func(e):return e.event=="impact_wood" and e.get("source_id")==id)
	var regrowth:=events_at("regrow_wood",at)
	var drops:=events_at("drop_wood",at)
	verify("both harvests take exactly three native axe contacts",impacts.size()==6 and impacts[2].t<=credits[0].t and impacts[3].t>regrowth[0].t)
	verify("the same real starter pine currently yields three unique bundles on each harvest including after regrowth",credits[0].tokens.size()==3 and credits[1].tokens.size()==3 and known.size()==6)
	verify("the same pine cannot be harvested again before the five-second regrowth",regrowth.size()==1 and absf(regrowth[0].t-credits[0].t-5.)<.002 and credits[1].t>regrowth[0].t)
	verify("wood drop is generated once at each depletion rather than once per bundle",drops.size()==2 and [drops[0].t,drops[1].t]==[credits[0].t,credits[1].t])
	var drop_starts:=cues.filter(func(c):return c.id=="drop_wood").map(func(c):return c.t)
	var deplete_starts:=cues.filter(func(c):return c.id=="deplete_wood").map(func(c):return c.t)
	var regrow_starts:=cues.filter(func(c):return c.id=="regrow_wood").map(func(c):return c.t)
	verify("control: native depletion cue starts on both depletion ticks",deplete_starts==[credits[0].t,credits[1].t])
	verify("baseline observation: both drop events lack a separate playback start in this paced run",drop_starts.is_empty() and regrow_starts==[regrowth[0].t])
	report={"source":id,"credits":credits,"regrowth_s":regrowth[0].t-credits[0].t,"seconds_regrowth_to_next_yield":credits[1].t-regrowth[0].t,"drop_event_ticks":[drops[0].t,drops[1].t],"effects_starts":cues,"impacts":impacts.map(func(e):return e.t)}
