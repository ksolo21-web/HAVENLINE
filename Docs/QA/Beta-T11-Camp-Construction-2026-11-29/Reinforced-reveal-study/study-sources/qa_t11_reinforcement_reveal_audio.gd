extends "res://tests/qa_t11_reinforced_shared_robust.gd"
## Realtime audio-only mix capture. Reuses exact receipt-gated art controller.
## Ambient, music, and unrelated physics are deliberately isolated.
const Presenter = preload("res://tests/t11_reinforcement_reveal.gd")
const WAVS={"build":"3bd7b162b259d5a571f02142836f052a745d015d728cc5332d5093e3433c46cb","reveal":"4a521b9029bea107f6c4417015f86394b564819d94b73b88ddad0cdcdb075dbe"}
const RATE_WAIT_PRE=.20
const RATE_WAIT_TAIL=1.29
var mix_capture:=AudioEffectCapture.new()
var done := false
var played_cues:Array[Dictionary]=[]
var wall_start:=0

func cue_signal(id:String,mixer_time:float,voice:int)->void:
	played_cues.append({"cue":id,"mixer_time":mixer_time,"voice":voice,"frames_pushed":mix_capture.get_pushed_frames(),"wall_tick_us":Time.get_ticks_usec()})

func sample_report(samples:PackedVector2Array,at:int,end:int)->Dictionary:
	var first:=clampi(at,0,samples.size())
	var last:=clampi(end,first,samples.size())
	var peak:=0.
	var squares:=0.
	for i:int in range(first,last):
		var s:Vector2=samples[i]
		peak=maxf(peak,maxf(absf(s.x),absf(s.y)))
		squares+=s.length_squared()
	var rms:=sqrt(squares/float(maxi(1,2*(last-first))))
	return {"frames":last-first,"peak_dbfs":linear_to_db(maxf(.0000001,peak)),"rms_dbfs":linear_to_db(maxf(.0000001,rms))}

func sample_rise(samples:PackedVector2Array,start:int,end:int)->int:
	for i:int in range(maxi(0,start),mini(samples.size(),end)):
		if maxf(absf(samples[i].x),absf(samples[i].y))>.006:return i
	return -1

func write_wav(samples:PackedVector2Array,mix_rate:int)->bool:
	var path:=stage_profile.path_join("T11-reinforced-native-mix.wav")
	if FileAccess.file_exists(path):return false
	var stream:=AudioStreamWAV.new()
	stream.format=AudioStreamWAV.FORMAT_16_BITS
	stream.stereo=true
	stream.mix_rate=mix_rate
	var packed:=PackedByteArray()
	packed.resize(samples.size()*4)
	for i:int in samples.size():
		packed.encode_s16(i*4,roundi(clampf(samples[i].x,-1.,1.)*32767.))
		packed.encode_s16(i*4+2,roundi(clampf(samples[i].y,-1.,1.)*32767.))
	stream.data=packed
	return stream.save_to_wav(path)==OK

func read_frame(zoom:float,_save:bool)->void:
	await super(zoom,false)
	if done or selected_kind!="candidate" or zoom!=1.:return
	done=true
	verify("same shared occupied-camp anchor and robust framing",selected_site.is_equal_approx(Vector2(-3.5,2.325)) and inspection["candidate-zoom-1.0"].framed)
	verify("actual sourced owned build and reveal assets are pinned",WAVS.keys().all(func(key:String):return FileAccess.get_sha256(ProjectSettings.globalize_path("res://assets/audio/"+key+".wav"))==WAVS[key]))
	var prior:Dictionary=field.inventory.snapshot()
	var mixer=field.sound
	var previous_mix:Dictionary=mixer._levels.duplicate()
	var muted_before:bool=mixer._muted
	mixer.set_mix_levels(0,0,1,false)
	mixer.set_muted(true,false)
	# Native field boot may already have issued a warning voice; isolate it
	# exactly as the source playback QA does before measuring its next cue.
	for old_voice:AudioStreamPlayer2D in mixer._voices:old_voice.stop()
	mixer.cue_started.connect(cue_signal)
	mix_capture.buffer_length=6.
	var tap_slot:=AudioServer.get_bus_effect_count(0)
	AudioServer.add_bus_effect(0,mix_capture)
	var hz:=roundi(AudioServer.get_mix_rate())
	var show:=Presenter.new()
	var receipt:={"target":Presenter.TARGET,"asset_sha":REINFORCED_SHA,"revision":1,"accepted_by_test_authority":true}
	verify("exact two-mesh presenter connected to native field mixer",show.configure(shelter,parts,cue,cue_text,mixer))
	await create_timer(.58).timeout
	mix_capture.clear_buffer()
	var baseline_frame:=mix_capture.get_pushed_frames()
	wall_start=Time.get_ticks_usec()
	await create_timer(RATE_WAIT_PRE).timeout
	mixer.set_muted(false,false)
	verify("audio-only run accepts a single QA receipt",show.accept(receipt,false,false) and not show.accept(receipt,false,false))
	var t0:=Time.get_ticks_usec()
	var dt:=0.
	while show.phase==Presenter.Phase.CONSTRUCTING and Time.get_ticks_usec()-t0 < 2400000:
		await process_frame
		var time_passed:=float(Time.get_ticks_usec()-t0)/1.e6
		show.advance(maxf(0.,time_passed-dt))
		dt=time_passed
	await create_timer(RATE_WAIT_TAIL).timeout
	var mix:=mix_capture.get_buffer(mix_capture.get_frames_available())
	verify("field mixer signalled only build then reveal with no rejected duplicate",played_cues.size()==2 and played_cues[0].cue=="build" and played_cues[1].cue=="reveal" and show.cue_results==[true,true] and show.installation_count==1)
	var build_i:=0
	var reveal_i:=0
	var cue_wall:=0.
	if played_cues.size()==2:
		build_i=int(played_cues[0].frames_pushed)-baseline_frame
		reveal_i=int(played_cues[1].frames_pushed)-baseline_frame
		cue_wall=float(played_cues[1].wall_tick_us-played_cues[0].wall_tick_us)/1.e6
	var build_rise:=sample_rise(mix, build_i-512,build_i+roundi(.34*hz))
	var reveal_rise:=sample_rise(mix, reveal_i-512,reveal_i+roundi(.34*hz))
	var build_stats:=sample_report(mix,build_i+roundi(.024*hz),build_i+roundi(.36*hz))
	var reveal_stats:=sample_report(mix,reveal_i+roundi(.024*hz),reveal_i+roundi(.36*hz))
	var pre:=sample_report(mix,0,build_i-roundi(.04*hz))
	var gap:=sample_report(mix,build_i+roundi(1.04*hz),reveal_i-roundi(.07*hz))
	verify("observed cue spacing follows unchanged 1.45s presentation",cue_wall>=Presenter.PHASE_TIME and cue_wall<=Presenter.PHASE_TIME+.13 and absf(float(reveal_i-build_i)/float(hz)-Presenter.PHASE_TIME)<.12)
	verify("actual Master samples contain both clear cue windows and silent separated windows",pre.frames>1000 and gap.frames>3000 and pre.peak_dbfs < -100. and gap.peak_dbfs < -65. and build_rise>=0 and reveal_rise>=0 and build_stats.peak_dbfs> -45. and reveal_stats.peak_dbfs> -45.)
	var root_stats:=sample_report(mix,0,mix.size())
	verify("unclipped stereo capture with zero overflow/discards",hz >= 32000 and mix.size()>hz*2 and root_stats.peak_dbfs<-.25 and mix_capture.get_discarded_frames()==0)
	verify("exact native mix decoded to playable stereo PCM16 WAV",write_wav(mix,hz))
	mixer.set_muted(true,false)
	await create_timer(.12).timeout
	var quiet:=Presenter.new()
	verify("quiet phase uses same authored asset and completion receipt without FX",quiet.configure(shelter,parts,cue,cue_text,mixer) and quiet.accept(receipt,true,true) and quiet.phase==Presenter.Phase.COMPLETE and quiet.elapsed==0. and quiet.cue_requests.is_empty() and cue.accessibility_name=="Reinforced shelter: construction complete.")
	mix_capture.clear_buffer()
	await create_timer(.6).timeout
	var silence:=mix_capture.get_buffer(mix_capture.get_frames_available())
	var quiet_stats:=sample_report(silence,0,silence.size())
	verify("actual muted completion is silent and retains text",quiet_stats.frames>hz*.4 and quiet_stats.peak_dbfs<-100. and played_cues.size()==2 and quiet.last_label=="Shelter\nready")
	for evidence:Dictionary in played_cues:
		evidence["captured_frame"]=int(evidence.frames_pushed)-baseline_frame
		evidence["capture_t_s"]=float(evidence.captured_frame)/float(hz)
		evidence["wall_from_measure_start_s"]=float(evidence.wall_tick_us-wall_start)/1.e6
		evidence.erase("wall_tick_us")
		evidence.erase("frames_pushed")
	var same:bool=field.inventory.snapshot()==prior and FileAccess.get_sha256(stage_profile.path_join(FIELD_SAVE.PRIMARY))==FIXTURE_SHA
	verify("actual isolated capture does not change native camp inventory or fixture bytes",same)
	print("T11_REINFORCEMENT_NATIVE_AUDIO "+JSON.stringify({"observed_events":played_cues,"mix_rate":hz,"capture_frames":mix.size(),"sample_stats":root_stats,"pre":pre,"silent_gap":gap,"build":build_stats,"reveal":reveal_stats,"audible_onset_frame_threshold_.006":{"build":build_rise,"reveal":reveal_rise},"quiet":quiet_stats,"discarded_frames":mix_capture.get_discarded_frames(),"wall_cue_separation_s":cue_wall,"pcm_duration_s":float(mix.size())/float(hz),"asset_sha":REINFORCED_SHA,"site":str(selected_site),"owned_wavs":WAVS,"unchanged_save":same,"capture_kind":"software Dummy audio-driver Master stereo capture; not same run as stills, no visually synchronized motion, subjective listening not assessed"}))
	AudioServer.remove_bus_effect(0,tap_slot)
	mixer.cue_started.disconnect(cue_signal)
	mixer.set_mix_levels(float(previous_mix.music),float(previous_mix.ambience),float(previous_mix.sfx),false)
	mixer.set_muted(muted_before,false)
