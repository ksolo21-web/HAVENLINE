extends RefCounted
## QA visual receipt replay only; no production transaction interface.
const ART_SHA := "3321c9829bd4b4acf1425b36abdc3415295136c6a497c3bcb0a4125ff44620d8"
const TARGET := "qa-reinforced-at-common-paid-camp"
const PHASE_TIME := 1.45
const CLIP := preload("res://tests/t11_reinforcement_reveal.gdshader")
const CHANNELS := [Vector4(1,0,0,0),Vector4(0,1,0,0),Vector4(0,0,1,0),Vector4(0,0,0,1),Vector4(.3333333,.3333333,.3333333,0)]
enum Phase { WAITING, CONSTRUCTING, COMPLETE }
var phase := Phase.WAITING
var elapsed := 0.0
var max_y := -INF
var min_y := INF
var visible_top := -INF
var asset: Node3D
var rows: Array[Dictionary] = []
var receipt_count := 0
var installation_count := 0
var cue_requests: Array[String] = []
var cue_results: Array[bool] = []
var cue: Control
var caption: Label
var sound
var audio_allowed := true
var last_label := ""

func configure(holder:Node3D, parts:Array[MeshInstance3D], card:Control, card_caption:Label, mixer) -> bool:
	if parts.size()!=2 or not is_instance_valid(holder):return false
	asset=holder
	cue=card
	caption=card_caption
	sound=mixer
	for part:MeshInstance3D in parts:
		if part.get_surface_override_material_count()!=part.mesh.get_surface_count():return false
		var world:=part.global_transform * part.get_aabb()
		max_y=maxf(max_y,world.end.y)
		min_y=minf(min_y,world.position.y)
		for idx in part.mesh.get_surface_count():
			var src:=part.get_active_material(idx) as StandardMaterial3D
			if src==null or src.albedo_texture==null:return false
			var begin:=part.get_surface_override_material(idx)
			var clip:=ShaderMaterial.new()
			clip.shader=CLIP
			clip.set_shader_parameter("base_map",src.albedo_texture)
			clip.set_shader_parameter("base_color",src.albedo_color)
			if src.roughness_texture!=null:clip.set_shader_parameter("gloss_map",src.roughness_texture)
			if src.metallic_texture!=null:clip.set_shader_parameter("metal_map",src.metallic_texture)
			clip.set_shader_parameter("rough_channel",CHANNELS[src.roughness_texture_channel])
			clip.set_shader_parameter("metal_channel",CHANNELS[src.metallic_texture_channel])
			clip.set_shader_parameter("surface_roughness",src.roughness)
			clip.set_shader_parameter("surface_metallic",src.metallic)
			clip.set_shader_parameter("use_normal",src.normal_enabled and src.normal_texture!=null)
			if src.normal_texture!=null:clip.set_shader_parameter("nrm_map",src.normal_texture)
			clip.set_shader_parameter("normal_strength",src.normal_scale)
			clip.set_shader_parameter("use_glow",src.emission_enabled)
			clip.set_shader_parameter("glow_multiply",src.emission_operator==BaseMaterial3D.EMISSION_OP_MULTIPLY)
			if src.emission_texture!=null:clip.set_shader_parameter("glow_map",src.emission_texture)
			clip.set_shader_parameter("glow_color",src.emission)
			clip.set_shader_parameter("glow_strength",src.emission_energy_multiplier)
			rows.append({"part":part,"index":idx,"begin":begin,"exact":src,"clip":clip})
	asset.hide()
	_status("Awaiting\nconfirm.","Reinforced shelter: awaiting construction confirmation.")
	return rows.size()==12 and is_finite(min_y) and is_finite(max_y) and max_y>min_y

func accept(witness: Dictionary, reduced_motion: bool, muted: bool) -> bool:
	var received: bool = typeof(witness.get("revision",null))==TYPE_INT and witness.get("revision")==1 and witness.get("target")==TARGET and witness.get("asset_sha")==ART_SHA and witness.get("accepted_by_test_authority")==true
	if phase != Phase.WAITING or not received:return false
	receipt_count+=1
	audio_allowed=not muted
	if reduced_motion:
		_finish(not muted)
		return true
	phase=Phase.CONSTRUCTING
	elapsed=0.
	visible_top=min_y-.015
	for row in rows:
		row.clip.set_shader_parameter("visible_top",visible_top)
		row.part.set_surface_override_material(row.index,row.clip)
	asset.show()
	_status("Building\nshelter","Reinforced shelter: construction in progress.")
	_emit("build")
	return true

func advance(delta: float) -> void:
	if phase!=Phase.CONSTRUCTING or not is_finite(delta) or delta <= 0.:return
	elapsed=minf(elapsed+delta,PHASE_TIME)
	var ratio:=elapsed/PHASE_TIME
	if ratio>=1. - .0000001:
		elapsed=PHASE_TIME
		_finish(true)
		return
	# Small ease at both endpoints; height and visibility are monotonic.
	var eased:=smoothstep(0.,1.,ratio)
	visible_top=lerpf(min_y-.015,max_y+.015,eased)
	for row in rows:row.clip.set_shader_parameter("visible_top",visible_top)

func _finish(with_sound:bool) -> void:
	phase=Phase.COMPLETE
	visible_top=max_y+.015
	installation_count+=1
	for row in rows:row.part.set_surface_override_material(row.index,row.begin)
	asset.show()
	_status("Shelter\nready","Reinforced shelter: construction complete.")
	if with_sound:_emit("reveal")

func _status(visible:String,accessible:String) -> void:
	caption.text=visible
	last_label=visible
	cue.accessibility_name=accessible
	cue.accessibility_live=1

func _emit(id:String) -> void:
	if not audio_allowed or not is_instance_valid(sound):return
	cue_requests.append(id)
	cue_results.append(sound.emit_event(id,asset.global_position))
