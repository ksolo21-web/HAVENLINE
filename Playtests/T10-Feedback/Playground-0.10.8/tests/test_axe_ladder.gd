extends SceneTree
## 0.10.8 / Warden issue 2: axe ladder 1-3-5-7-9, never 10; SAVE_VERSION 17
## playground reset (rename, fresh start, one-time notice); KEY_U shortcut removed.
const Inventory = preload("res://field_inventory.gd")
const Progress = preload("res://field_progression.gd")
const FieldSave = preload("res://field_save.gd")
const Profile = preload("res://opening_save.gd")
var failures: Array[String] = []

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failures.append(label)

func fresh() -> Inventory:
	var inv := Inventory.new()
	inv.configure(Progress.offers())
	return inv

func source(path: String) -> String:
	return FileAccess.get_file_as_string(path)

func profile_dir(tag: String) -> String:
	var leaf := Profile.PREFIX + tag + str(OS.get_process_id())
	var path := "/tmp/" + leaf
	DirAccess.make_dir_recursive_absolute(path)
	for f in DirAccess.get_files_at(path): DirAccess.remove_absolute(path.path_join(f))
	var m := FileAccess.open(path.path_join(Profile.SENTINEL), FileAccess.WRITE)
	m.store_string(Profile.MARK)
	m.close()
	return path

func write_profile(dir: String, state: Dictionary) -> String:
	var payload := JSON.stringify(state)
	var text := JSON.stringify({"format": 1, "payload": payload, "sha256": payload.sha256_text()})
	var f := FileAccess.open(dir.path_join(FieldSave.PRIMARY), FileAccess.WRITE)
	f.store_string(text)
	f.close()
	return text

func _initialize() -> void:
	# Ladder values from the single tuning home.
	check(Progress.ADDITIONAL_AXES == ["orbit_upgrade_5", "orbit_upgrade_7", "orbit_upgrade_9"], "ladder offers are _5/_7/_9 only")
	check(not Progress.PREREQUISITES.has("orbit_upgrade_10") and not Progress.OFFERS.has("orbit_upgrade_10") and not Progress.TITLES.has("orbit_upgrade_10"), "orbit_upgrade_10 removed")
	check(Progress.TITLES["orbit_upgrade_9"] == "Equip 2 axes (9 total)", "title for _9")
	var want := {"orbit_upgrade": {"stone": 6, "meat": 4}, "orbit_upgrade_5": {"stone": 12, "meat": 4}, "orbit_upgrade_7": {"stone": 12, "meat": 6}, "orbit_upgrade_9": {"stone": 18, "meat": 8}}
	for id in want: check(Progress.OFFERS[id] == want[id], "cost %s = %s" % [id, want[id]])
	check(preload("res://weapon_orbit.gd").MAX_TOOLS == 10, "weapon_orbit MAX_TOOLS stays 10")
	# Walk the ladder.
	var inv := fresh()
	var seen: Array[int] = [inv.equipped_axes()]
	for id in [Progress.AXES] + Progress.ADDITIONAL_AXES:
		inv.paid[id] = inv.costs[id].duplicate()
		seen.append(inv.equipped_axes())
	check(seen == [1, 3, 5, 7, 9], "equipped axes climb 1-3-5-7-9 (got %s)" % [seen])
	check(10 not in seen, "the ladder never reaches 10")
	check(not inv.offer_open("orbit_upgrade_10"), "no offer opens past 9")
	check(not "legacy_full_orbit" in inv, "legacy_full_orbit removed from the inventory")
	check(int(inv.snapshot().version) == 17 and not inv.snapshot().has("legacy_full_orbit"), "snapshot is version 17 without legacy_full_orbit")
	var rt := fresh()
	check(rt.restore(fresh().snapshot()), "a fresh v17 snapshot restores (staged restores accept only v17)")
	# Old axe=10 save (v16, legacy_full_orbit) cannot skip the ladder.
	var old := fresh().snapshot()
	old.version = 16
	old.legacy_full_orbit = true
	var direct := fresh()
	check(not direct.restore(old) and direct.equipped_axes() == 1, "a v16 full-orbit state is refused by restore (stays at 1 axe)")
	var dir := profile_dir("axe")
	var args := PackedStringArray([Profile.FLAG + dir])
	var earlier := FileAccess.open(dir.path_join(Progress.PLAYGROUND_RESET_BACKUP), FileAccess.WRITE)
	earlier.store_string("older backup")
	earlier.close()
	var old_text := write_profile(dir, old)
	var save := FieldSave.new()
	check(save.configure(args), "disposable profile configured")
	var loaded := fresh()
	var result := save.load_into(loaded)
	check(result == ERR_FILE_NOT_FOUND, "a v16 profile loads as a fresh start (ERR_FILE_NOT_FOUND, got %d)" % result)
	check(save.playground_reset, "playground_reset set so the HUD shows the one-time notice")
	check(not FileAccess.file_exists(dir.path_join(FieldSave.PRIMARY)), "old primary moved aside")
	check(FileAccess.get_file_as_string(dir.path_join(Progress.PLAYGROUND_RESET_BACKUP)) == old_text, "renamed to %s, overwriting the earlier backup" % Progress.PLAYGROUND_RESET_BACKUP)
	check(loaded.equipped_axes() == 1, "after the reset the player starts at 1 axe")
	# Next launch: fresh v17 profile loads normally, no notice.
	check(save.commit(loaded) == OK, "fresh v17 profile commits")
	var again := FieldSave.new()
	again.configure(args)
	check(again.load_into(fresh()) == OK and not again.playground_reset, "v17 profile loads with no reset notice")
	# Version above 17 is rejected as before (corrupt path), file untouched.
	var future := fresh().snapshot()
	future.version = 18
	var future_text := write_profile(dir, future)
	var newer := FieldSave.new()
	newer.configure(args)
	check(newer.load_into(fresh()) == ERR_FILE_CORRUPT and not newer.playground_reset, "a v18 profile is rejected (ERR_FILE_CORRUPT)")
	check(FileAccess.get_file_as_string(dir.path_join(FieldSave.PRIMARY)) == future_text, "a v18 profile is left in place")
	# HUD notice text and KEY_U removal.
	check(Progress.PLAYGROUND_RESET_NOTICE == "Playground reset for this test build.", "notice text")
	check(source("res://field_opening.gd").contains("Progress.PLAYGROUND_RESET_NOTICE"), "field_opening shows the notice")
	check(not source("res://field_opening.gd").contains("KEY_U") and not source("res://orbit_opening.gd").contains("KEY_U"), "KEY_U handler deleted (field_opening and orbit_opening)")
	print("AXE_LADDER ", JSON.stringify({"failures": failures, "passed": failures.is_empty()}))
	quit(0 if failures.is_empty() else 1)
