extends SceneTree
## Run at realtime with --headless --audio-driver Dummy. This examines the mix
## produced by Godot, including imported WAV decoding, each voice and its send.
const FieldAudio = preload("res://field_audio.gd")
var bank: FieldAudio
var tap := AudioEffectCapture.new()
var errors: Array[String] = []
var report := {"cues":{}, "music":{}, "aliases":{}}
var last_cue := ""
var tap_slot := -1

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, description: String) -> void:
	if not condition:
		errors.append(description)
		push_error(description)

func stop_voices() -> void:
	bank._stop_voices()

# Dummy mixes on a real-time audio thread, independently of --fixed-fps.
# Give each simulated frame its real interval while the existing mix windows run.
func wait_for_mix(seconds: float) -> void:
	var start := Time.get_ticks_usec()
	for frame_index in ceili(seconds * 60.0):
		var deadline := start + roundi((frame_index + 1) * 1000000.0 / 60.0)
		var remaining := deadline - Time.get_ticks_usec()
		if remaining > 0:
			OS.delay_usec(remaining)
		await process_frame

func measure(seconds: float) -> Dictionary:
	tap.clear_buffer()
	await wait_for_mix(seconds)
	var samples := tap.get_buffer(tap.get_frames_available())
	var left_squared := 0.0
	var right_squared := 0.0
	var peak := 0.0
	for sample in samples:
		left_squared += sample.x * sample.x
		right_squared += sample.y * sample.y
		peak = maxf(peak, maxf(absf(sample.x), absf(sample.y)))
	return {"frames":samples.size(),"rms_dbfs":snappedf(linear_to_db(maxf(.0000001,sqrt((left_squared+right_squared)/maxi(1,samples.size()*2)))),.01),
		"right_minus_left_db":snappedf(linear_to_db(sqrt(maxf(.0000001,right_squared)/maxf(.0000001,left_squared))),.01),
		"peak_dbfs":snappedf(linear_to_db(maxf(.0000001,peak)),.01)}

func run() -> void:
	bank = FieldAudio.new()
	root.add_child(bank)
	bank.set_muted(false,false)
	bank.set_mix_levels(0,0,1,false)
	bank.cue_started.connect(func(cue:String, _time:float, _slot:int): last_cue=cue)
	tap.buffer_length = 3.
	tap_slot = AudioServer.get_bus_effect_count(0)
	AudioServer.add_bus_effect(0,tap)
	await wait_for_mix(.18)
	check(bank._ready_to_play,"all streams imported")
	for id: String in FieldAudio.CUES:
		stop_voices()
		await wait_for_mix(.075)
		check(bank.emit_event(id),id+" accepted")
		var sample: Dictionary = await measure(.29)
		report.cues[id]=sample
		check(sample.frames>2000 and sample.peak_dbfs > -65.0, id+" reaches Master")
	report["gate_pan"] = {}
	for direction in [-1, 0, 1]:
		stop_voices()
		await wait_for_mix(.17)
		check(bank.emit_event("gate_latch", Vector3(9.0 * direction, 0.0, 0.0)), "spatial latch accepted")
		var sample: Dictionary = await measure(.29)
		report.gate_pan[str(direction)] = sample
		check(sample.peak_dbfs > -65.0 and absf(sample.right_minus_left_db - 2.36 * direction) < .20,
			"gate latch keeps its centered or directional balance")
	stop_voices()
	bank.set_mix_levels(1,0,0,false)
	for state in ["field","camp","threat"]:
		bank.set_music_state(state)
		await wait_for_mix(1.5)
		var sample: Dictionary = await measure(.65)
		report.music[state]=sample
		check(sample.frames>2000 and sample.rms_dbfs > -55.,state+" music reaches Master")
	# Monitor the actual conveyor stem on its own while the other ambience is muted.
	bank.set_mix_levels(0,1,0,false)
	for key in ["wind", "fire"]:
		AudioServer.set_bus_mute(AudioServer.get_bus_index(bank._loops[key].bus), true)
	bank.set_conveyor_proximity(1.)
	await wait_for_mix(.9)
	var running := await measure(.30)
	bank.set_conveyor_proximity(0.)
	await wait_for_mix(1.8)
	var stopped := await measure(.30)
	check(running.rms_dbfs > -42 and stopped.rms_dbfs < running.rms_dbfs - 35.,"moving conveyor is audible and idle conveyor fades")
	report["conveyor_motor"] = {"working":running, "idle":stopped}
	for key in ["wind", "fire"]:
		AudioServer.set_bus_mute(AudioServer.get_bus_index(bank._loops[key].bus), false)
	bank.set_mix_levels(0,0,1,false)
	var routing: Dictionary = FieldAudio.ALIASES.duplicate()
	for kind: String in FieldAudio.ORE_PITCH:
		for action in ["impact","deplete","drop","deposit","spend","regrow"]:
			routing[action+"_"+kind] = action+"_stone"
	for key: String in routing:
		stop_voices()
		bank._last.clear()
		check(bank.emit_event(key) and last_cue==routing[key],key+" routes")
		report.aliases[key]=last_cue
	bank.set_muted(true,false)
	await wait_for_mix(.22)
	var muted: Dictionary = await measure(.25)
	check(muted.peak_dbfs < -100. and not bank.emit_event("owl_equip"), "muted field is silent")
	check(bank.rejected_event_count==0 and tap.get_discarded_frames()==0, "complete cue routing with no discarded frames")
	report["mute"]=muted
	report["failures"]=errors
	report["mix_rate"]=AudioServer.get_mix_rate()
	print("FIELD_AUDIO_PLAYBACK ",JSON.stringify(report))
	AudioServer.remove_bus_effect(0,tap_slot)
	root.remove_child(bank)
	bank.free()
	await wait_for_mix(.32)
	quit(0 if errors.is_empty() else 1)
