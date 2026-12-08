extends Node3D

const STRONGBOX := "res://assets/level_complete/strongbox.glb"
const STRONGBOX_LID_OPEN := 130.0
const STRONGBOX_LID_TIME := 0.45
const CRATE := "res://assets/station_kit/cargo_crate.glb"
const OWL := "res://assets/settlement_people/expedition_owl_authored.glb"
const GUARDIAN := "res://assets/pets/guardian_dog.glb"
var world
var embers: GPUParticles3D
var vessel: Node3D
var models := {}
var loading: Array[String] = []
var reveal: Array = []
var reduced_motion := false

func warm(path: String) -> void:
	if models.has(path) or path in loading or not ResourceLoader.exists(path): return
	if ResourceLoader.load_threaded_request(path, "PackedScene") == OK:
		loading.append(path)
		set_process(true)

func warm_guardian() -> void:
	if ResourceLoader.exists(GUARDIAN):
		warm(GUARDIAN)

func _show_guardian() -> void:
	var authored := models.has(GUARDIAN)
	var dog := Node3D.new()
	dog.name = "ConfirmedGuardianDog" if authored else "GuardianDogStandIn"
	var model: Node3D = models[GUARDIAN if authored else CRATE].instantiate()
	dog.add_child(model)
	vessel.add_child(dog)
	if not authored:
		model.scale *= 0.45
		var label := Label3D.new()
		label.text = "Guardian dog · placeholder"
		label.position.y = 0.65
		label.font_size = 26
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		dog.add_child(label)
	var rest := Vector3(0.85, -0.35, 0.0)
	dog.position = rest
	var players := model.find_children("*", "AnimationPlayer", true, false)
	if reduced_motion:
		_play_dog_motion(players, "idle")
		return
	dog.position += Vector3(1.1, 0, 0.35)
	_play_dog_motion(players, "walk")
	var walk := dog.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	walk.tween_property(dog, "position", rest, 0.7)
	walk.tween_callback(_play_dog_motion.bind(players, "idle"))

func _play_dog_motion(players: Array, motion: String) -> void:
	for player: AnimationPlayer in players:
		for clip in player.get_animation_list():
			if motion in clip.to_lower():
				player.play(clip)
				return

func _ready() -> void:
	set_process(false)

func _exit_tree() -> void:
	for path: String in loading:
		if ResourceLoader.load_threaded_get_status(path) in [ResourceLoader.THREAD_LOAD_IN_PROGRESS, ResourceLoader.THREAD_LOAD_LOADED]:
			ResourceLoader.load_threaded_get(path)

func _process(_dt: float) -> void:
	for path: String in loading.duplicate():
		match ResourceLoader.load_threaded_get_status(path):
			ResourceLoader.THREAD_LOAD_IN_PROGRESS: continue
			ResourceLoader.THREAD_LOAD_LOADED:
				models[path] = ResourceLoader.load_threaded_get(path)
		loading.erase(path)
	if not reveal.is_empty(): _show_vessel()
	if loading.is_empty(): set_process(false)

func install(host) -> void:
	world = host

func _hearth() -> Vector3:
	return world.field_env.buy_anchor.global_position + Vector3.UP * 0.35

func burst(cap: int) -> void:
	if DisplayServer.get_name() == "headless": return
	clear()
	embers = GPUParticles3D.new()
	embers.name = "CompletionEmbers"
	embers.emitting = false
	embers.amount = cap
	embers.lifetime = 1.6
	embers.one_shot = true
	embers.explosiveness = 0.83
	embers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var motion := ParticleProcessMaterial.new()
	motion.direction = Vector3.UP
	motion.spread = 58.0
	motion.initial_velocity_min = 0.35
	motion.initial_velocity_max = 1.4
	motion.gravity = Vector3(0, -1.8, 0)
	embers.process_material = motion
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.albedo_color = Color(1.0, 0.48, 0.11, 0.58)
	var shard := BoxMesh.new()
	shard.size = Vector3(0.017, 0.033, 0.017)
	shard.material = glow
	embers.draw_pass_1 = shard
	add_child(embers)
	embers.global_position = _hearth()
	embers.emitting = true

func open(grants: Array, reduce_motion: bool) -> void:
	reduced_motion = reduce_motion
	if not grants.any(func(row): return row.kind in ["gems", "pet", "pet_token"]): return
	reveal = grants.duplicate(true)
	warm(CRATE)
	warm(STRONGBOX)
	if reveal.any(func(row): return row.kind == "pet" and row.get("species") == "dog"):
		warm_guardian()
	if reveal.any(func(row): return row.kind == "pet" and row.get("species") == "owl"):
		warm(OWL)
	_show_vessel()

func _show_vessel() -> void:
	if not models.has(CRATE) or STRONGBOX in loading: return
	if not is_instance_valid(vessel):
		_place_crate()
	if reveal.any(func(row): return row.kind == "pet" and row.get("species") == "dog"):
		if GUARDIAN in loading: return
		_show_guardian()
	if models.has(OWL) and reveal.any(func(row): return row.kind == "pet" and row.get("species") == "owl"):
		vessel.global_position = _hearth() + Vector3(1.15, 0.0, 0.0)
		var owl: Node3D = models[OWL].instantiate()
		owl.name = "ConfirmedOwl"
		var spread: Node3D = owl.find_child("SkyboundSentinel", true, false)
		var folded: Node3D = owl.find_child("FrostwingPathfinder", true, false)
		spread.visible = not reduced_motion
		folded.visible = reduced_motion
		owl.scale = Vector3.ONE * 1.8
		owl.position = Vector3.UP * 0.45
		vessel.add_child(owl)
		if not reduced_motion:
			owl.position += Vector3(0.0, 0.55, 0.35)
			var landing := owl.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			landing.tween_property(owl, "position", Vector3.UP * 0.45, 0.5)
			landing.tween_callback(spread.hide)
			landing.tween_callback(folded.show)
	if OWL not in loading: reveal = []

func _place_crate() -> void:
	# Loom's strongbox (cargo_crate split into body + lid) replaces the grey crate. The plain crate
	# stays only as the fallback if the strongbox failed to load, and as the dog stand-in model.
	var strongbox: bool = models.has(STRONGBOX)
	vessel = models[STRONGBOX if strongbox else CRATE].instantiate() as Node3D
	vessel.name = "ConfirmedCompletionStrongbox" if strongbox else "ConfirmedCompletionCrate"
	add_child(vessel)
	vessel.global_position = _hearth() + Vector3(0.7, 0.0, 0.0)
	if strongbox: _open_strongbox_lid()

func _open_strongbox_lid() -> void:
	# The glTF vertex paint is imported but left off; same fix as field_station_kit.gd.
	for mesh: MeshInstance3D in vessel.find_children("*", "MeshInstance3D", true, false):
		var paint := mesh.get_active_material(0) as BaseMaterial3D
		if paint != null and paint.resource_name == "Havenline Supply Paint":
			paint.vertex_color_use_as_albedo = true
	var hinge := vessel.find_child("LidHinge", true, false) as Node3D
	if hinge == null: return
	if reduced_motion:
		hinge.rotation_degrees.x = -STRONGBOX_LID_OPEN
		return
	var lid := hinge.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	lid.tween_property(hinge, "rotation_degrees:x", -STRONGBOX_LID_OPEN, STRONGBOX_LID_TIME)

func clear() -> void:
	reveal = []
	for effect in [embers, vessel]:
		if is_instance_valid(effect):
			effect.hide()
			effect.queue_free()
	embers = null
	vessel = null
