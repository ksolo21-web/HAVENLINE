extends SceneTree
const Service = preload("res://store/store_service.gd")
var count := 0
var errors := 0
func check(ok: bool, label: String) -> void:
	count += 1
	if not ok:
		errors += 1
		push_error(label)
func boot(path: String):
	var s = Service.new()
	s.boot(path, true)
	return s
func _initialize() -> void:
	var good := ProjectSettings.globalize_path("user://field-store.cfg")
	var bad := ProjectSettings.globalize_path("user://fault/field-store.cfg")
	check(DirAccess.make_dir_recursive_absolute(bad) == OK, "write-fault path")
	var s = boot(good)
	for id: String in ["cos_c1_coat_ember", "cos_truck_paint_aurora", "cos_garage_paint_aurora"]:
		check(s.purchase(id).granted, "fake purchase")
		check(not s.wearing(id), "not equipped initially")
		var original := FileAccess.get_sha256(good)
		s.entitlements.path = bad
		check(not s.select_look(id), "failed equip reports false")
		check(FileAccess.get_sha256(good) == original and not boot(good).wearing(id), "failed equip doesn't reach disk")
		check(s.wearing(id) == (not OS.get_cmdline_user_args().has("--rollback")), "in-memory equip reflects expected variant")
		s.entitlements.path = good
		check(s.select_look(id) and boot(good).wearing(id), "equip retry survives reopen")
		original = FileAccess.get_sha256(good)
		s.entitlements.path = bad
		check(not s.unequip(id), "failed unequip reports false")
		check(FileAccess.get_sha256(good) == original and boot(good).wearing(id), "failed unequip doesn't reach disk")
		check(s.wearing(id) == OS.get_cmdline_user_args().has("--rollback"), "in-memory unequip reflects expected variant")
		s.entitlements.path = good
		if not s.wearing(id):
			check(not s.unequip(id) and boot(good).wearing(id), "stock retry ignored because memory already cleared")
			check(s.select_look(id), "recover stock memory")
		check(s.unequip(id) and not boot(good).wearing(id), "valid unequip survives reopen")
	print(JSON.stringify({"assertions":count,"failures":errors}))
	quit(0 if errors == 0 else 1)
