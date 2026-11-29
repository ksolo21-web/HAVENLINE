extends "res://tests/qa_t11_reinforced_shared_robust.gd"
const Reveal=preload("res://tests/t11_reinforcement_reveal.gd")
const WAVS={"build":"3bd7b162b259d5a571f02142836f052a745d015d728cc5332d5093e3433c46cb","reveal":"4a521b9029bea107f6c4417015f86394b564819d94b73b88ddad0cdcdb075dbe"}
const STEP=1./60.
var done_reveal := false
var emitted: Array[String]=[]
var available_captures: Array[String]=[]
var checkpoints: Array[Dictionary]=[]
var wanted := ""
var diagnostic_half := OS.get_cmdline_user_args().has("--t11-reveal-half")
var capture_sizes: Array[Dictionary]=[]
var preserve_nodes: Array[Transform3D]=[]

func same_transforms() -> bool:
	for i:int in parts.size():
		if not parts[i].global_transform.is_equal_approx(preserve_nodes[i]):return false
	return true

func restore_material(presenter:Reveal) -> bool:
	for row in presenter.rows:
		if row.part.get_active_material(row.index) != row.exact:return false
		if row.part.get_surface_override_material(row.index) != row.begin:return false
	return true

func update_motion_card() -> bool:
	var correct:bool=reflow_cue()
	return correct and cue.get_global_rect().encloses(cue_title.get_global_rect()) and cue.get_global_rect().encloses(cue_text.get_global_rect()) and not cue_title.get_global_rect().intersects(cue_text.get_global_rect())

func _audio_probe(id:String,_clock:float,_voice:int) -> void:
	if WAVS.has(id):emitted.append(id)

func diagnostic_frame(shot:String) -> void:
	if wanted!=shot or DisplayServer.get_name()=="headless":return
	await process_frame
	await process_frame
	root.scaling_3d_scale=1./3. if diagnostic_half else 1./6.
	RenderingServer.force_draw()
	var img:=root.get_texture().get_image()
	var filename:="T11-reveal-%s.jpg"%shot
	var output:=stage_profile.path_join(filename)
	var expected_raster:=Vector2i(1092,984) if diagnostic_half else Vector2i(2184,1968)
	var ok:=img!=null and not img.is_empty() and img.get_size()==expected_raster and not FileAccess.file_exists(output) and img.save_jpg(output,.92)==OK
	verify("isolated actual rendered stage "+shot,ok)
	if ok:
		available_captures.append(filename)
		capture_sizes.append({"stage":shot,"window":str(root.size),"logical_view":str(root.get_visible_rect()),"stretch":str(root.content_scale_size),"render_scale_3d":root.scaling_3d_scale,"cut_world_y":checkpoints[-1].clipping_y if not checkpoints.is_empty() and shot in ["base","gable","complete"] else null})

func read_frame(zoom:float,_save:bool) -> void:
	if diagnostic_half and selected_kind=="candidate":
		root.size=Vector2i(1092,984)
		await process_frame
		await process_frame
		# The resize correctly arms the production-facing quarantine. Only
		# in this fixed-pose QA route, cross out and back before posing;
		# don't clear the latch directly or replace native touch behavior.
		var outside:Vector2 = selected_stand - Vector2(combined.EXIT_RANGE+.18,0.)
		field.actor.global_position=Vector3(outside.x,field.actor.global_position.y,outside.y)
		for _i in 5:field.follow_camera(STEP)
	await super(zoom,false)
	if done_reveal or selected_kind!="candidate" or zoom!=1.:return
	done_reveal=true
	verify("uses previously proved front-readable shared site before starting visual test",selected_site.is_equal_approx(Vector2(-3.5,2.325)))
	var native_before:Dictionary=field.inventory.snapshot()
	for a:String in OS.get_cmdline_user_args():
		if a.begins_with("--t11-reveal-shot="):wanted=a.trim_prefix("--t11-reveal-shot=")
	if not wanted.is_empty():
		verify("one recognized graphical phase requested",wanted in ["pending","base","gable","complete","quiet"] and DisplayServer.get_name()!="headless")
	# Neither test action nor audio preference may mutate any persisted settings.
	var audio_before:bool=field.sound._muted
	field.sound.set_muted(false,false)
	verify("exact owned native build and reveal WAVs present",WAVS.keys().all(func(n:String):return FileAccess.get_sha256(ProjectSettings.globalize_path("res://assets/audio/"+n+".wav"))==WAVS[n]))
	field.sound.cue_started.connect(_audio_probe)
	var witness:={"target":Reveal.TARGET,"asset_sha":REINFORCED_SHA,"revision":1,"accepted_by_test_authority":true}
	for part in parts:preserve_nodes.append(part.global_transform)
	var show:=Reveal.new()
	verify("exact twelve geometry surfaces configured",show.configure(shelter,parts,cue,cue_text,field.sound))
	var invalid:=witness.duplicate()
	invalid["asset_sha"]="wrong"
	verify("unaccepted or wrong receipt cannot voice cue, reveal or install",not show.accept({},false,false) and not show.accept(invalid,false,false) and show.receipt_count==0 and not shelter.visible and emitted.is_empty() and update_motion_card())
	await diagnostic_frame("pending")
	verify("same fixed world anchor accepts one exact test witness",show.accept(witness,false,false) and not show.accept(witness,false,false) and show.phase==Reveal.Phase.CONSTRUCTING and same_transforms() and update_motion_card())
	var start_y:=show.visible_top
	show.advance(-1.)
	show.advance(NAN)
	verify("bad tick leaves visual state unchanged",show.visible_top==start_y and show.elapsed==0.)
	var ascending:=true
	var both:=true
	var grounded := true
	for i in 87:
		var before:=show.visible_top
		show.advance(STEP)
		ascending=ascending and show.visible_top>=before
		grounded=grounded and same_transforms()
		if show.phase==Reveal.Phase.CONSTRUCTING:
			for row in show.rows:
				both=both and row.part.get_surface_override_material(row.index)==row.clip and is_equal_approx(float(row.clip.get_shader_parameter("visible_top")),show.visible_top)
		if i+1 in [22,59,87]:
			var name: String = {22:"base",59:"gable",87:"complete"}[i+1]
			checkpoints.append({"phase":name,"elapsed":show.elapsed,"clipping_y":show.visible_top,"position_unchanged":same_transforms(),"status":show.last_label})
			await diagnostic_frame(name)
		await process_frame
	verify("opaque reveal progresses floor upward over 1.45 simulation seconds",ascending and both and grounded and checkpoints[0].clipping_y>show.min_y and checkpoints[1].clipping_y<show.max_y and is_equal_approx(show.elapsed,Reveal.PHASE_TIME))
	verify("completion restores every original PBR slot and fixed geometry",show.phase==Reveal.Phase.COMPLETE and shelter.visible and show.last_label=="Shelter\nready" and same_transforms() and restore_material(show) and update_motion_card())
	verify("supplemental original native mixer voices exactly one start and one finish",emitted==["build","reveal"] and show.cue_results==[true,true])
	show.advance(8.)
	verify("duplicate buffered receipt cannot replay visibility or cue",not show.accept(witness,false,false) and show.receipt_count==1 and show.installation_count==1 and emitted.size()==2)
	var quiet:=Reveal.new()
	field.sound.set_muted(true,false)
	field.opening_hud.set_reduced_motion(true)
	verify("quiet case uses same authored surfaces and native reduced-motion flag",quiet.configure(shelter,parts,cue,cue_text,field.sound) and field.opening_hud.reduced_motion)
	verify("muted, reduced-motion presentation skips sweep with same spoken-ready and readable state",quiet.accept(witness,true,true) and quiet.phase==Reveal.Phase.COMPLETE and quiet.elapsed==0. and quiet.installation_count==1 and quiet.cue_requests.is_empty() and emitted.size()==2 and cue.accessibility_name=="Reinforced shelter: construction complete." and cue.accessibility_live==1 and same_transforms() and restore_material(quiet) and update_motion_card())
	await diagnostic_frame("quiet")
	verify("duplicate quiet receipt cannot introduce visual or audio repeats",not quiet.accept(witness,true,true) and quiet.installation_count==1 and emitted.size()==2)
	field.sound.cue_started.disconnect(_audio_probe)
	field.sound.set_muted(audio_before,false)
	field.opening_hud.set_reduced_motion(false)
	var unchanged:bool=field.inventory.snapshot()==native_before and FileAccess.get_sha256(stage_profile.path_join(FIELD_SAVE.PRIMARY))==FIXTURE_SHA
	verify("visual timeline and mute never modify native camp journal or file",unchanged)
	if not wanted.is_empty():verify("one exact phase frame captured",available_captures.size()==1)
	print("T11_REINFORCED_REVEAL "+JSON.stringify({"asset_sha":REINFORCED_SHA,"site":str(selected_site),"fixed_anchor":grounded,"timing_kind":"60 simulated samples per second; not device timing","duration_s":Reveal.PHASE_TIME,"checkpoints":checkpoints,"native_audio_events":emitted,"native_audio_cue_results":show.cue_results,"wav_sha":WAVS,"audio_capture":false,"quiet":{"immediate":true,"emitted":quiet.cue_requests,"accessible_ready":cue.accessibility_name},"saved_game_unchanged":unchanged,"captures":available_captures,"capture_raster":capture_sizes,"scope":"Exact authored base-up QA visual effect on a synthetic witness. No live construction or transaction, no native physics activation, no audio recording."}))
