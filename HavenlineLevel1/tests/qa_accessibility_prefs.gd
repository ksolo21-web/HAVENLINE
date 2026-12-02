extends SceneTree

const Access = preload("res://field_accessibility.gd")
var checks := {}
var failures: Array[String] = []
var directory := ""

func _initialize() -> void:
	run.call_deferred()

func check(label: String, passed: bool) -> void:
	checks[label] = passed
	if not passed:
		failures.append(label)
		push_error(label)

func write_cfg(path: String, contents: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(contents)
	file.close()

func run() -> void:
	directory = OS.get_cache_dir().path_join("accessibility-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	DirAccess.make_dir_recursive_absolute(directory)
	var prefs := Access.new()
	check("default path and defaults are unchanged", prefs.path == "user://field-accessibility.cfg" and
		prefs.values == {"large_ui": false, "reduced_motion": false, "captions": false, "right_stick": false} and prefs.appearance == "System")
	var cfg := directory.path_join("prefs.cfg")
	prefs.path = cfg
	prefs.load_preferences()
	for option: String in Access.OPTIONS:
		check("toggle " + option, prefs.toggle(option) == OK)
	var loaded := Access.new()
	loaded.path = cfg
	loaded.load_preferences()
	check("all toggle values round-trip", loaded.values == prefs.values and loaded.values.values().all(func(v): return v == true))
	var bytes := FileAccess.get_file_as_string(cfg)
	check("existing cfg layout and boolean values", "[display]" in bytes and "[accessibility]" in bytes and "captions=true" in bytes)
	for index in Access.Aurora.MODES.size():
		var mode: String = Access.Aurora.MODES[(index + 1) % Access.Aurora.MODES.size()]
		check("cycle through " + mode, prefs.cycle_appearance() == OK and prefs.appearance == mode)
		loaded.load_preferences()
		check("reload " + mode, loaded.appearance == mode)
	bytes = FileAccess.get_file_as_string(cfg)
	check("unknown toggle leaves bytes unchanged", prefs.toggle("unknown") == ERR_INVALID_PARAMETER and FileAccess.get_file_as_string(cfg) == bytes)

	write_cfg(cfg, "[display]\n\nappearance=\"Dark\"\n\n[accessibility]\n\nlarge_ui=true\nreduced_motion=false\ncaptions=true\nright_stick=false\n")
	loaded.load_preferences()
	check("old writer's cfg round-trips", loaded.appearance == "Dark" and loaded.values ==
		{"large_ui": true, "reduced_motion": false, "captions": true, "right_stick": false})
	write_cfg(cfg, "")
	loaded.load_preferences()
	check("empty cfg leaves already loaded preferences alone", loaded.appearance == "Dark" and
		loaded.values.large_ui and loaded.values.captions)

	write_cfg(cfg, "[display]\nappearance=\"Retro\"\n[accessibility]\ncaptions=\"true\"\nright_stick=1\nunknown=true\n")
	var guarded := Access.new()
	guarded.path = cfg
	guarded.load_preferences()
	check("unknown option and wrong types are ignored", guarded.values == Access.OPTIONS and guarded.appearance == "System")
	for invalid in ["", "[display]\nappearance=\"Dark\"\n[accessibility\ncaptions=true"]:
		write_cfg(cfg, invalid)
		var printing := Engine.print_error_messages
		guarded.load_preferences()
		check("empty or malformed cfg keeps defaults " + str(invalid.length()), guarded.values == Access.OPTIONS and
			guarded.appearance == "System" and Engine.print_error_messages == printing)
	check("can replace malformed cfg on next toggle", guarded.toggle("captions") == OK)
	guarded.path = directory.path_join("absent").path_join("prefs.cfg")
	check("unwritable option rolls back", guarded.toggle("captions") != OK and guarded.values.captions)
	check("unwritable appearance rolls back", guarded.cycle_appearance() != OK and guarded.appearance == "System")
	DirAccess.remove_absolute(cfg)
	DirAccess.remove_absolute(directory)
	print("ACCESSIBILITY_PREFS ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
