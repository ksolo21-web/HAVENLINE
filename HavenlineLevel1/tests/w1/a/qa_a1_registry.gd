extends SceneTree

const Registry = preload("res://w1/seams/registry.gd")
const ID := "world1.baseline"
var checked := 0
var failures: Array[String] = []

func _initialize() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Registry.MANIFEST))
	var default: Dictionary = Registry.load_default()
	check("fixture registries carry no runtime hooks", default.get("runtime_hooks") == [])
	check("only baseline declared active", default.get("active_system_ids") == [ID])
	deny("null is not a manifest", null)
	var v := data.duplicate(true)
	v.api_version = 2
	deny("API mismatch", v)
	v = data.duplicate(true)
	v.systems.push_back(v.systems[0].duplicate())
	deny("duplicate system", v)
	v = data.duplicate(true)
	v.systems.push_back(system("world1.combat", true, []))
	deny("cannot enable provisional system", v)
	v = data.duplicate(true)
	v.systems.push_back(system("world1.combat", false, ["world1.unknown"]))
	deny("missing dependency", v)
	v.systems[1].dependencies = ["world1.combat"]
	deny("self dependency", v)
	v.systems[1].dependencies = ["world1.online"]
	v.systems.push_back(system("world1.online", false, ["world1.combat"]))
	deny("dependency cycle", v)
	v = data.duplicate(true)
	v.systems.push_back(system("world1.unknown", false, [ID]))
	deny("unknown fixture ID", v)
	v = data.duplicate(true)
	v.systems.push_back(system("world1.combat", false, [ID]))
	check("known disabled fixture never registers an active adapter", Registry.inspect(v).get("active_system_ids") == [ID])
	v = data.duplicate(true)
	v.tests = [{"case_id":"test.fake","runner":"res://evil.gd","fixture_hash":"0".repeat(64),"expected_result":"pass"}]
	deny("unknown test runner", v)
	v.tests = [null]
	deny("malformed test case", v)
	v.tests = false
	deny("test inventory must be an array", v)
	v = data.duplicate(true)
	v.save_sections = [{"section_id":"save.proof","version":1,"validation":"strict","migration_owner":"lane_c"}]
	allow_inert("save metadata is inert", v)
	v.save_sections[0].migration_owner = "client"
	deny("unknown migration owner", v)
	v.save_sections[0].migration_owner = "lane_c"
	v.save_sections[0].version = true
	deny("boolean is not a save version", v)
	v.save_sections[0].version = 1
	v.save_sections[0].validation = "lenient"
	deny("save schema cannot opt out of validation", v)
	v = data.duplicate(true)
	v.hud_slots = [{"slot_id":"hud.proof","safe_area":"cover","order":1,"pointer_owner":"lane_a"}]
	allow_inert("HUD metadata is inert", v)
	v.hud_slots[0].order = 0.5
	deny("fractional HUD order", v)
	v.hud_slots[0].order = 1
	v.hud_slots[0].pointer_owner = "unknown"
	deny("unknown pointer owner", v)
	v.hud_slots[0].pointer_owner = "lane_a"
	v.hud_slots[0].safe_area = "default"
	deny("unknown safe area", v)
	for wrong: Variant in [[], {}, false, 1.25, null]:
		v = data.duplicate(true)
		v.systems[0].phase = wrong
		deny("baseline phase must be a string", v)
		v = data.duplicate(true)
		v.systems.push_back(system("world1.combat", false, [ID]))
		v.systems[1].phase = wrong
		deny("fixture phase must be a string", v)
		v = data.duplicate(true)
		v.save_sections = [{"section_id":"save.proof","version":1,"validation":wrong,"migration_owner":"lane_c"}]
		deny("save validation mode must be a string", v)
	print("A1 REGISTRY ", checked - failures.size(), "/", checked, " checks; failures=", failures)
	quit(0 if failures.is_empty() else 1)

func system(id: String, enabled: bool, deps: Array) -> Dictionary:
	return {"system_id":id, "api_version":1, "dependencies":deps, "enabled":enabled, "phase":"fixture"}

func check(label: String, result: bool) -> void:
	checked += 1
	if not result:
		failures.push_back(label)

func allow_inert(label: String, value: Variant) -> void:
	var result := Registry.inspect(value)
	check(label, result.get("ok") == true and result.get("active_system_ids") == [ID] and result.get("runtime_hooks") == [])

func deny(label: String, value: Variant) -> void:
	var result := Registry.inspect(value)
	check(label, result.get("ok") == false and result.get("active_system_ids") == [] and result.get("runtime_hooks") == [])
