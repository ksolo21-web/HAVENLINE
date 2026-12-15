extends SceneTree

const Human := preload("res://field_human.gd")
const Survivor := preload("res://field_survivor.gd")
const Scene := preload("res://field_opening.tscn")
const Session := preload("res://tests/lifecycle_test_profile.gd")
const BONES := [
	"Root", "Pelvis", "Chest", "Head",
	"UpperArm.L", "Forearm.L", "Palm.L", "UpperArm.R", "Forearm.R", "Palm.R",
	"Thigh.L", "Shin.L", "Foot.L", "Toe.L", "Thigh.R", "Shin.R", "Foot.R", "Toe.R",
]
## The survivor body (crew_forester_m) also carries the v8 shoulder bones between Chest and UpperArm.
const FORESTER_EXTRA := ["Clavicle.L", "Clavicle.R"]
var failures: Array[String] = []
var measured := {}

func _initialize() -> void:
	Session.prepare_headless_fields(self)
	run.call_deferred()

func check(condition: bool, label: String) -> void:
	if not condition: failures.append(label)

func bounds(model: Node3D, relative: Transform3D) -> AABB:
	var first := true
	var box := AABB()
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var sample: AABB = (relative * mesh.global_transform) * mesh.mesh.get_aabb()
		box = sample if first else box.merge(sample)
		first = false
	return box

func inspect_raw(id: String, model: Node3D) -> void:
	var raw := bounds(model, model.global_transform.affine_inverse())
	check(absf(raw.size.y - 1.90) < .01 and absf(raw.position.y) < .01, id + " stands 1.90 m with boots at zero")
	var rig := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var expected: Array = BONES + (FORESTER_EXTRA if id == "crew_forester_m" else [])
	check(rig.get_bone_count() == expected.size(), id + " rig bone count")
	for bone in expected:
		var slot := rig.find_bone(bone)
		check(slot >= 0 and rig.get_bone_rest(slot).basis.is_equal_approx(Basis.IDENTITY), id + " " + bone)
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for slot in mesh.mesh.get_surface_count():
			var material := mesh.get_active_material(slot)
			check(material != null and material.resource_name != "Turnaround head", id + " authored material")
	measured[id] = raw.size.y

func inspect_live(id: String, model: Node3D) -> void:
	var box := bounds(model, Transform3D.IDENTITY)
	measured[id] = box.size.y
	check(absf(box.size.y - 1.90) < .01, id + " live scale")

func run() -> void:
	for id: String in Human.PORTRAITS:
		var model := Human.PORTRAITS[id].instantiate() as Node3D
		root.add_child(model)
		inspect_raw(id, model)
		model.free()
	var field = Scene.instantiate()
	root.add_child(field)
	field.set_physics_process(false)
	field.persist_requested = false
	check(field.survivor.actor.identity == "crew_forester_m", "Live forester uses the selected body")
	inspect_live("live_forester", field.survivor.actor.body_model)
	var journal: Dictionary = field.inventory.settlement
	journal.campaign = field.settlement_loop.Rules.CAMPAIGN.duplicate(true)
	journal.campaign.crew2 = field.settlement_loop.Rules.SECOND_CREW.duplicate(true)
	var hauler := Survivor.new()
	field.add_child(hauler)
	hauler.setup_hauler(field)
	check(hauler.actor.identity == "crew_hauler_f", "Live hauler uses the selected body")
	inspect_live("live_hauler", hauler.actor.body_model)
	for id: String in field.counter.CUSTOMER_PORTRAITS:
		var customer: Node3D = field.survivor.make_customer(id)
		field.add_child(customer)
		inspect_live("live_" + id, customer.body_model)
	field.defense_tower.art.set_build_progress(1.0)
	var ballista = field.defense_tower.art.crew
	check(ballista != null and ballista.rig != null, "The paid tower has an authored operator")
	if ballista != null and ballista.rig != null:
		inspect_live("live_ballista", ballista)
	print("LOOM_SETTLEMENT_BODIES ", JSON.stringify({"heights_m": measured, "failures": failures}))
	await Session.drain_field_audio(self, field)
	field.free()
	quit(int(not failures.is_empty()))
