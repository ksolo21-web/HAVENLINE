extends "res://tests/qa_t11_basic_placement.gd"

var cue_rows:Array=[]
var paced := "--paced" in OS.get_cmdline_user_args()

func wait_ticks(count:int) -> void:
	for i in count:
		if paced:OS.delay_msec(17)
		await physics_frame
func gait_events() -> Array:
	return field.events.filter(func(e):return e.event in ["step_camp","step_snow"])

func walk(at:Vector3) -> bool:
	for i in 280:
		if move_to([at.x,at.z],.20): return true
		await wait_ticks(1)
	steer(Vector2.ZERO)
	return false

func drag(index:int, at:Vector2, delta:Vector2) -> void:
	var ev:=InputEventScreenDrag.new()
	ev.index=index
	ev.position=at+delta
	ev.relative=delta
	root.push_input(ev,true)

func writer(_profile:String) -> void:
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2"]:open_site(id)
	await wait_ticks(30)
	field.sound.cue_started.connect(func(e,t,voice):
		if e in ["step_snow","step_camp"]:cue_rows.append({"event":e,"t":t,"voice":voice}))
	var gate:Vector3=field.gates[1].global_position
	var interior:=gate-Vector3(1.4,0,0)
	var exterior:=gate+Vector3(3.55,0,0)
	field.actor.global_position=Vector3(.65,0,1.65)
	field.sound.set_muted(false,false)
	field.events.clear()
	var forward:=true
	for at in [Vector3(2.8,0,1.15),interior,exterior]:
		forward=(await walk(at)) and forward
	verify("normal movement crosses the real open east gate to snow",forward and not field.field_env.is_inside_camp(field.actor.global_position))
	await wait_ticks(30)
	var events:=gait_events()
	verify("unmuted play records both camp and snow contacts",events.any(func(e):return e.event=="step_camp") and events.any(func(e):return e.event=="step_snow"))
	var initial_audio_ok:=cue_rows.any(func(e):return e.event=="step_camp") and cue_rows.any(func(e):return e.event=="step_snow")
	if paced:verify("both surface Foley samples actually start with paced mixer",initial_audio_ok)
	var outside:=(events.filter(func(e):return e.event=="step_snow"))
	var inside:=(events.filter(func(e):return e.event=="step_camp"))
	var swapped:Array=[]
	for e in events:
		var at:=Vector3(e.x,0,e.z)
		if field.field_env.is_inside_camp(at)!=(e.event=="step_camp"):
			swapped.append(e)
	var idle:=gait_events().size()
	await wait_ticks(45)
	verify("settled idle emits no extra contacts",gait_events().size()==idle)
	var muted_start:=cue_rows.size()
	var muted_game_start:=gait_events().size()
	field.sound.set_muted(true,false)
	var back:=await walk(interior)
	verify("muted control still walks back inside and records step contacts",back and field.field_env.is_inside_camp(field.actor.global_position) and gait_events().size()>muted_game_start)
	verify("muted return starts no step samples",cue_rows.size()==muted_start)
	var muted_contacts:int=gait_events().size()-muted_game_start
	field.sound.set_muted(false,false)
	steer(Vector2.ZERO)
	await wait_ticks(40)
	var point:=Vector2(225,330)
	touch(19,point,true)
	drag(19,point,Vector2(65,0))
	await wait_ticks(15)
	verify("gameplay touch is held at lifecycle interruption",field.touch_id==19)
	field.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	field.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	await wait_ticks(32)
	var settled:=field.actor.global_position as Vector3
	var sound_count:=cue_rows.size()
	drag(19,point,Vector2(90,0))
	touch(19,point+Vector2(90,0),false)
	await wait_ticks(60)
	verify("stale touch after resume neither walks nor emits steps",field.touch_id<0 and settled.distance_to(field.actor.global_position)<.003 and cue_rows.size()==sound_count)
	report={"source":"98452ed03810338e1c18132a50ea97e09cb99bc2","gate_xz":[gate.x,gate.z],"initial_camp_contacts":inside.size(),"initial_snow_contacts":outside.size(),"initial_unmuted_sample_starts":muted_start,"muted_return_contacts":muted_contacts,"both_surface_samples_started":initial_audio_ok,"paced":paced,"wrong_surface_by_sole":swapped,"unmuted_events":events,"cue_starts":cue_rows}
	print("SOLE_BOUNDARY ",JSON.stringify(swapped))
