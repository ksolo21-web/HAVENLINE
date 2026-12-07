extends Node
## Guardian dog v4f locomotion. The dog's clips are authored in place, so the
## pose is driven from the dog's actual ground travel each frame: idle (0 m/s),
## walk (0.75 m/s) and run (5.0 m/s) share one stride cadence, and each clip's
## playback rate is scaled so the planted paws travel at the real ground speed.
## bite_lunge plays once over the locomotion and is never time-scaled.
const LIBRARY := &"guardian_dog"
## In-game travel speeds (m/s). They equal the speeds the clips were authored for.
const RUN_SPEED := 5.0
const WALK_SPEED := 0.75
## Planted-paw speed of each clip at its native rate, measured from
## assets/pets/guardian_dog.glb v4f (median stance travel of all four paws):
## walk 0.750 m/s (0.743-0.756 interquartile), run 5.01 m/s (4.85-5.11).
const WALK_AUTHORED_SPEED := 0.75
const RUN_AUTHORED_SPEED := 5.0
## Imported clip name -> [authored length (s), loops].
const CLIPS := {
	"idle": [6.0, true],
	"walk": [0.8, true],
	"run": [0.433, true],
	"bite_lunge": [1.333, false],
}
const SPEED_SMOOTHING := 14.0
var body: Node3D
var player: AnimationPlayer
var tree: AnimationTree
var ground_speed := 0.0
var gait_weight := 0.0
var moving_weight := 0.0
var stride_hz := 0.0
var walk_length := 0.0
var run_length := 0.0
var face_travel := true
var _previous := Vector3.INF

## Attach to the travelling dog node. Returns null (and leaves the model alone)
## when the model has no AnimationPlayer carrying all four clips, so the
## missing-file stand-in keeps working.
static func attach(dog: Node3D, model: Node3D):
	var found := model.find_children("*", "AnimationPlayer", true, false)
	if found.size() != 1: return null
	var motion = load("res://guardian_dog_motion.gd").new()
	if not motion.bind(found[0]):
		motion.free()
		return null
	motion.name = "GuardianDogMotion"
	motion.body = dog
	dog.add_child(motion)
	return motion

static func clip_name(player: AnimationPlayer, state: String) -> StringName:
	for original: StringName in player.get_animation_list():
		var name := String(original).get_file().to_lower()
		if name == state or name == state + "_loop": return original
	return &""

func bind(found: AnimationPlayer) -> bool:
	player = found
	var library := AnimationLibrary.new()
	for state: String in CLIPS:
		var original := clip_name(player, state)
		if original.is_empty(): return false
		library.add_animation(state, player.get_animation(original))
	player.add_animation_library(LIBRARY, library)
	walk_length = library.get_animation("walk").length
	run_length = library.get_animation("run").length
	player.stop()
	tree = AnimationTree.new()
	tree.name = "GuardianDogGait"
	player.get_parent().add_child(tree)
	tree.anim_player = tree.get_path_to(player)
	tree.root_node = tree.get_path_to(player.get_node(player.root_node))
	var graph := AnimationNodeBlendTree.new()
	for state in ["idle", "walk", "run", "bite_lunge"]:
		var sample := AnimationNodeAnimation.new()
		sample.animation = String(LIBRARY) + "/" + state
		graph.add_node(state, sample)
	for state in ["walk", "run"]:
		graph.add_node(state + "_rate", AnimationNodeTimeScale.new())
		graph.connect_node(state + "_rate", 0, state)
	var gait := AnimationNodeBlend2.new()
	gait.sync = true
	graph.add_node("gait", gait)
	graph.connect_node("gait", 0, "walk_rate")
	graph.connect_node("gait", 1, "run_rate")
	var movement := AnimationNodeBlend2.new()
	movement.sync = true
	graph.add_node("movement", movement)
	graph.connect_node("movement", 0, "idle")
	graph.connect_node("movement", 1, "gait")
	var bite := AnimationNodeOneShot.new()
	bite.fadein_time = 0.08
	bite.fadeout_time = 0.15
	graph.add_node("bite", bite)
	graph.connect_node("bite", 0, "movement")
	graph.connect_node("bite", 1, "bite_lunge")
	graph.connect_node("output", 0, "bite")
	tree.tree_root = graph
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	tree.active = true
	observe(0.0, 0.0)
	return tree.is_active()

## Gait parameters for a ground speed: [gait weight (walk 0 -> run 1),
## moving weight (idle 0 -> moving 1), shared stride frequency in Hz].
static func gait_for(speed: float, walk_len: float, run_len: float) -> Vector3:
	var walk_stride := walk_len * WALK_AUTHORED_SPEED
	var run_stride := run_len * RUN_AUTHORED_SPEED
	var gait := clampf(inverse_lerp(WALK_SPEED, RUN_SPEED, speed), 0.0, 1.0)
	return Vector3(gait, smoothstep(0.02, 0.3, speed), speed / lerpf(walk_stride, run_stride, gait))

func observe(speed: float, dt: float) -> void:
	if not is_instance_valid(tree): return
	ground_speed = maxf(0.0, speed) if is_finite(speed) else 0.0
	var gait := gait_for(ground_speed, walk_length, run_length)
	gait_weight = gait.x
	moving_weight = gait.y
	stride_hz = gait.z
	# Both loops advance at one cadence; each rate puts the planted paws at
	# the actual ground speed (rate 1.0 exactly at 0.75 and 5.0 m/s).
	tree.set("parameters/walk_rate/scale", stride_hz * walk_length)
	tree.set("parameters/run_rate/scale", stride_hz * run_length)
	tree.set("parameters/gait/blend_amount", gait_weight)
	tree.set("parameters/movement/blend_amount", moving_weight)
	tree.advance(dt)

func bite() -> void:
	tree.set("parameters/bite/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

func biting() -> bool:
	return bool(tree.get("parameters/bite/active"))

func current() -> String:
	if biting(): return "bite_lunge"
	if moving_weight < 0.5: return "idle"
	return "run" if gait_weight >= 0.5 else "walk"

func _process(dt: float) -> void:
	if not is_instance_valid(body) or dt <= 0.0: return
	var here := body.global_position
	var travel := Vector3.ZERO if _previous == Vector3.INF else here - _previous
	travel.y = 0.0
	_previous = here
	var measured := travel.length() / dt
	var speed := lerpf(ground_speed, measured, 1.0 - exp(-SPEED_SMOOTHING * dt))
	# The authored dog faces +Z.
	if face_travel and travel.length() > 0.0005:
		var facing := body.global_rotation
		facing.y = lerp_angle(facing.y, atan2(travel.x, travel.z), 1.0 - exp(-12.0 * dt))
		body.global_rotation = facing
	observe(speed, dt)
