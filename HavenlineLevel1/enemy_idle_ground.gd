extends RefCounted
## Ground correction for the Idle clip of Loom's final enemy GLBs
## (assets/field/*.glb from #174). Their Idle clips dip the lowest foot below
## the model origin, so a grounded enemy sinks into the snow while idling.
## correct_idle() lifts the hip track of the Idle clip by the measured dip, so
## idle has no ground penetration and the other clips are left untouched.
## Loaders call it once per instantiated model; the GLBs themselves stay as
## delivered. Lifts are metres in model space, measured by
## tests/test_enemy_idle_ground.gd over 120 Idle samples per model.

const MODELS := {
	"polar_bear": "res://assets/field/polar_bear.glb",
	"alpha_wolf": "res://assets/field/alpha_wolf.glb",
	"raider": "res://assets/field/raider.glb",
	"pilferer": "res://assets/field/pilferer.glb",
}
const IDLE_LIFT := {
	"polar_bear": 0.0641,
	"alpha_wolf": 0.0084,
	"raider": 0.0330,
	"pilferer": 0.0354,
}
const META := &"havenline_idle_ground_lift"
## Spawn-path call counts, keyed by enemy kind. Tests read this; it is not saved.
static var applied := {}


static func find_first(node: Node, type: String) -> Node:
	if node.is_class(type): return node
	for child in node.get_children():
		var hit := find_first(child, type)
		if hit: return hit
	return null


## Lifts the Idle clip of an instantiated enemy model. Safe to call for every
## instance: the shared Animation resource is corrected only once.
static func correct_idle(model: Node3D, kind: String) -> void:
	applied[kind] = int(applied.get(kind, 0)) + 1
	var lift: float = IDLE_LIFT.get(kind, 0.0)
	if lift <= 0.0: return
	var player := find_first(model, "AnimationPlayer") as AnimationPlayer
	var skeleton := find_first(model, "Skeleton3D") as Skeleton3D
	if player == null or skeleton == null or not player.has_animation("Idle"): return
	var clip := player.get_animation("Idle")
	if clip.has_meta(META): return
	clip.set_meta(META, lift)
	for track in clip.get_track_count():
		if clip.track_get_type(track) != Animation.TYPE_POSITION_3D: continue
		var bone := skeleton.find_bone(String(clip.track_get_path(track).get_concatenated_subnames()))
		if bone < 0: continue
		# Topmost animated bone carries the body; convert a model-space lift
		# into that bone's parent space.
		var parent := skeleton.get_bone_parent(bone)
		var parent_basis := skeleton.global_transform.basis
		if parent >= 0: parent_basis = parent_basis * skeleton.get_bone_global_rest(parent).basis
		parent_basis = (model.global_transform.basis.inverse() * parent_basis)
		var delta := parent_basis.inverse() * Vector3(0.0, lift, 0.0)
		for key in clip.track_get_key_count(track):
			clip.track_set_key_value(track, key, clip.track_get_key_value(track, key) + delta)
		return
